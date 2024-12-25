with GNAT.OS_Lib;
with RPIO.Mmap;

with System;
with Interfaces.C;

package body RPIO is
   function Make_Driver(Device_Path : String := "/dev/gpiomem") return Driver is
      use GNAT.OS_Lib;
      use RPIO.Mmap;
      use Interfaces.C;

      File   : File_Descriptor;
      Region : System.Address;
   begin
      return Self : Driver do
        File := Open_Read_Write (Device_Path, Binary);
        Assert_Success (File);
        Region := Mmap.Mmap
          (Addr   => System.Null_Address,
           Size   => size_t (GPIO_Port'Size/8),
           Prot   => PROT_READ + PROT_WRITE,
           Flags  => MAP_SHARED,
           Fd     => File,
          Offset => 0);
        Close (File);
        Assert_Success (Region);

        Self.Port := Port_Conversion.To_Pointer (Region);
      end return;
   end Make_Driver;

   --  TODO dispose of Driver.Region

   function Pin
     (Self : aliased in out Driver'Class;
      Index : Pin_Index) return GPIO_Point is
   begin
      return (Parent => Self'Access, Index => Index);
   end Pin;

   overriding function Support
     (This : GPIO_Point; Capa : Capability) return Boolean is
      use HAL.GPIO;
   begin
      case Capa is
         when Input | Output | Floating | Pull_Up | Pull_Down => return True;
         when others => return False;
      end case;
   end Support;

   overriding function Mode
     (This : GPIO_Point) return GPIO_Mode is
      To_GPIO_Mode : array (FSEL) of GPIO_Mode :=
        (Input  => HAL.GPIO.Input,
         Output => HAL.GPIO.Output,
         others => HAL.GPIO.Unknown_Mode);

      Register : GPFSEL_Index;
      Field    : FSEL_Index;
   begin
      Function_Select_Index (This.Index, Register, Field);
      return To_GPIO_Mode
        (This.Parent.Port.Function_Select_Registers (Register) (Field));
   end Mode;

   overriding procedure Set_Mode
     (This : in out GPIO_Point; Mode : GPIO_Config_Mode) is
      To_FSEL : array (GPIO_Config_Mode) of FSEL :=
        (HAL.GPIO.Input  => Input,
         HAL.GPIO.Output => Output);

      Register : GPFSEL_Index;
      Field    : FSEL_Index;
   begin
      Function_Select_Index (This.Index, Register, Field);
      This.Parent.Port.Function_Select_Registers (Register) (Field) :=
        To_FSEL (Mode);
   end Set_Mode;

   overriding function Pull_Resistor
     (This : GPIO_Point) return GPIO_Pull_Resistor is
   begin
      return This.Parent.Resistor_Mode (This.Index);
   end Pull_Resistor;

   overriding procedure Set_Pull_Resistor
     (This : in out GPIO_Point; Pull : GPIO_Pull_Resistor) is
      To_PUD : array (GPIO_Pull_Resistor) of PUD :=
        (HAL.GPIO.Floating  => Off,
         HAL.GPIO.Pull_Up   => Pull_Up,
         HAL.GPIO.Pull_Down => Pull_Down);
   begin
      Pull_Resistor_Mode
        (Self    => This.Parent.Port.all,
         Indexes => (0 => This.Index),
         Mode    => To_PUD (Pull));
      This.Parent.Resistor_Mode (This.Index) := Pull;
   end Set_Pull_Resistor;

   overriding function Set (This : GPIO_Point) return Boolean is
   begin
      return Test (This.Parent.Port.all, This.Index);
   end Set;

   overriding procedure Set (This : in out GPIO_Point) is
   begin
      Set (This.Parent.Port.all, This.Index);
   end Set;

   overriding procedure Clear (This : in out GPIO_Point) is
   begin
      Clear (This.Parent.Port.all, This.Index);
   end Clear;

   overriding procedure Toggle (This : in out GPIO_Point) is
   begin
      if This.Set then
         This.Clear;
      else
         This.Set;
      end if;
   end Toggle;

   procedure Function_Select_Index
     (Index    : Pin_Index;
      Register : out GPFSEL_Index;
      Field    : out FSEL_Index) is
      Elements : constant Integer := Integer (GPFSEL'Last);
   begin
      Register := GPFSEL_Index (Integer (Index) / Elements);
      Field    := FSEL_Index (Integer (Index) mod Elements);
   end Function_Select_Index;

   procedure Set (Self : in out GPIO_Port; Index : Pin_Index) is
   begin
      Self.Pin_Output_Set (Index) := True;
   end Set;

   procedure Clear (Self : in out GPIO_Port; Index : Pin_Index) is
   begin
      Self.Pin_Output_Clear (Index) := True;
   end Clear;

   function Test (Self : GPIO_Port; Index : Pin_Index) return Boolean is
   begin
      return Self.Pin_Level (Index);
   end Test;

   procedure Pull_Resistor_Mode
     (Self : in out GPIO_Port; Indexes : Pin_Indexes; Mode : PUD) is
   begin
      Self.Pull_Resistor_Mode := Mode;

      delay 0.00002; -- uhh, how much for ~150 cycles?

      for Index of Indexes loop
         Self.Pull_Resistor_Clock (Index) := True;
      end loop;

      delay 0.00002;

      Self.Pull_Resistor_Mode := Off;
      for Index of Indexes loop
         Self.Pull_Resistor_Clock (Index) := False;
      end loop;
   end Pull_Resistor_Mode;
end RPIO;
