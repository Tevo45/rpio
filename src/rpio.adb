with GNAT.OS_Lib;
with RPIO.Mmap;

with System;
with System.Address_Image;
with Interfaces.C;

package body RPIO is
   Region_Size : constant Integer := GPIO_Port'Size/8;

   function Make_Driver (Address : System.Address) return Driver is
   begin
      return Self : Driver do
        Self.Port := Port_Conversion.To_Pointer (Address);
      end return;
   end Make_Driver;

   function Make_Driver
     (Device_Path : String := "/dev/gpiomem";
      Offset      : File_Offset := 0) return Driver
   is
      use GNAT.OS_Lib;
      use RPIO.Mmap;
      use Interfaces.C;

      File   : File_Descriptor;
      Region : System.Address;
   begin
      File := Open_Read_Write (Device_Path, Binary);
      Assert_Success (File);
      Region := Mmap.Mmap
        (Addr   => System.Null_Address,
         Size   => size_t (Region_Size),
         Prot   => PROT_READ + PROT_WRITE,
         Flags  => MAP_SHARED,
         Fd     => File,
         Offset => Offset);
      Close (File);
      Assert_Success (Region);

      return Make_Driver (Region);
   end Make_Driver;

   overriding procedure Finalize (E : in out Driver) is
      use Interfaces.C;
   begin
      Mmap.Munmap (E.Port'Address, size_t (Region_Size));
   end Finalize;

   function Pin
     (Self : aliased in out Driver'Class;
      Index : Pin_Index) return GPIO_Point
   is
   begin
      return (Parent => Self'Access, Index => Index);
   end Pin;

   --  Pin interface

   function Index (This : GPIO_Point) return Pin_Index is
   begin
      return This.Index;
   end Index;

   overriding function Support
     (This : GPIO_Point; Capa : Capability) return Boolean
   is
      use HAL.GPIO;
   begin
      case Capa is
         when Input | Output | Floating | Pull_Up | Pull_Down => return True;
         when others => return False;
      end case;
   end Support;

   function Mode
     (This : GPIO_Point) return Function_Select
   is
   begin
      return Peek (This.Parent.Port.GPFSEL, This.Index);
   end Mode;

   overriding function Mode
     (This : GPIO_Point) return GPIO_Mode
   is
      To_GPIO_Mode : array (Function_Select) of GPIO_Mode :=
        (Input  => HAL.GPIO.Input,
         Output => HAL.GPIO.Output,
         others => HAL.GPIO.Unknown_Mode);
   begin
      return To_GPIO_Mode (This.Mode);
   end Mode;

   procedure Set_Mode
     (This : in out GPIO_Point; Mode : Function_Select)
   is
   begin
      Poke (This.Parent.Port.GPFSEL, This.Index, Mode);
   end Set_Mode;

   overriding procedure Set_Mode
     (This : in out GPIO_Point; Mode : GPIO_Config_Mode)
   is
      To_Function_Select : array (GPIO_Config_Mode) of Function_Select :=
        (HAL.GPIO.Input  => Input,
         HAL.GPIO.Output => Output);
   begin
      This.Set_Mode (To_Function_Select (Mode));
   end Set_Mode;

   overriding function Pull_Resistor
     (This : GPIO_Point) return GPIO_Pull_Resistor
   is
   begin
      return This.Parent.Resistor_Mode (This.Index);
   end Pull_Resistor;

   overriding procedure Set_Pull_Resistor
     (This : in out GPIO_Point; Pull : GPIO_Pull_Resistor)
   is
      To_Pull_Resistor_Mode
        : array (GPIO_Pull_Resistor) of Pull_Resistor_Mode :=
        (HAL.GPIO.Floating  => Off,
         HAL.GPIO.Pull_Up   => Pull_Up,
         HAL.GPIO.Pull_Down => Pull_Down);
   begin
      Set_Pull_Resistor
        (Self    => This.Parent.Port.all,
         Indexes => (0 => This.Index),
         Mode    => To_Pull_Resistor_Mode (Pull));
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

   --  Function select operations

   procedure To_Function_Select_Index
     (Index    : Pin_Index;
      Register : out Function_Select_Register_Index;
      Field    : out Function_Select_Index)
   is
      Elements : constant Integer := Function_Select_Register'Length;
   begin
      Register := Function_Select_Register_Index
        (Integer (Index) / Elements);
      Field    := Function_Select_Index
        (Integer (Index) mod Elements);
   end To_Function_Select_Index;

   function Peek
     (Set   : Function_Select_Register_Set;
      Index : Pin_Index) return Function_Select
   is
      Register : Function_Select_Register_Index;
      Field    : Function_Select_Index;
   begin
      To_Function_Select_Index (Index, Register, Field);
      return Set (Register) (Field);
   end Peek;

   procedure Poke
     (Set   : in out Function_Select_Register_Set;
      Index : Pin_Index;
      Value : Function_Select)
   is
      Register : Function_Select_Register_Index;
      Field    : Function_Select_Index;
   begin
      To_Function_Select_Index (Index, Register, Field);
      Set (Register) (Field) := Value;
   end Poke;

   --  Flag register operations

   procedure To_Flag_Index
     (Index    : Pin_Index;
      Register : out Flag_Register_Index;
      Flag     : out Flag_Index)
   is
   begin
      Register := Flag_Register_Index (Index / Flag_Register'Size);
      Flag     := Flag_Index (Index mod Flag_Register'Size);
   end To_Flag_Index;

   function Mask (N : Flag_Index) return Flag_Register is
   begin
      return Shift_Left (1, Integer (N));
   end Mask;

   function Peek (Set : Flag_Register_Set; Index : Pin_Index) return Boolean is
      Register : Flag_Register_Index;
      Flag     : Flag_Index;
   begin
      To_Flag_Index (Index, Register, Flag);
      return (Set (Register) and Mask (Flag)) /= 0;
   end Peek;

   procedure Poke
     (Set   : in out Flag_Register_Set;
      Index : Pin_Index;
      Value : Boolean)
   is
      Register : Flag_Register_Index;
      Flag     : Flag_Index;
   begin
      To_Flag_Index (Index, Register, Flag);
      Set (Register) := Mask (Flag);
   end Poke;

   --

   procedure Set (Self : in out GPIO_Port; Index : Pin_Index) is
   begin
      Poke (Self.GPSET, Index, True);
   end Set;

   procedure Clear (Self : in out GPIO_Port; Index : Pin_Index) is
   begin
      Poke (Self.GPCLR, Index, True);
   end Clear;

   function Test (Self : GPIO_Port; Index : Pin_Index) return Boolean is
   begin
      return Peek (Self.GPLEV, Index);
   end Test;

   procedure Set_Pull_Resistor
     (Self : in out GPIO_Port; Indexes : Pin_Indexes; Mode : Pull_Resistor_Mode)
   is
   begin
      Self.GPPUD := Mode;

      delay 0.00002; -- uhh, how much for ~150 cycles?

      for Index of Indexes loop
         Poke (Self.GPPUDCLK, Index, True);
      end loop;

      delay 0.00002;

      Self.GPPUD := Off;
      for Index of Indexes loop
         Poke (Self.GPPUDCLK, Index, False);
      end loop;
   end Set_Pull_Resistor;
end RPIO;
