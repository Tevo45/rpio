with GNATCOLL.Mmap; use GNATCOLL.Mmap;

with Ada.Text_IO; use Ada.Text_IO;

package body RPIO is
   function Make_Driver(Device_Path : String := "/dev/gpiomem") return Driver is
      File : Mapped_File;
   begin
      return Self : Driver do
        File := Open_Write (Device_Path);
        Self.Region := Read (File, Mutable => True);
        Close (File);

        Self.Port := Port_Conversion.To_Pointer (Data_Address (Self.Region));
      end return;
   end Make_Driver;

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
   begin
      return HAL.GPIO.Unknown_Mode;
   end Mode;

   overriding procedure Set_Mode
     (This : in out GPIO_Point; Mode : GPIO_Config_Mode) is
   begin
      null;
   end Set_Mode;

   overriding function Pull_Resistor
     (This : GPIO_Point) return GPIO_Pull_Resistor is
   begin
      return HAL.GPIO.Floating;
   end Pull_Resistor;

   overriding procedure Set_Pull_Resistor
     (This : in out GPIO_Point; Pull : GPIO_Pull_Resistor) is
   begin
      null;
   end Set_Pull_Resistor;

   overriding function Set (This : GPIO_Point) return Boolean is
   begin
      return False;
   end Set;

   overriding procedure Set (This : in out GPIO_Point) is
   begin
      null;
   end Set;

   overriding procedure Clear (This : in out GPIO_Point) is
   begin
      null;
   end Clear;

   overriding procedure Toggle (This : in out GPIO_Point) is
   begin
      if This.Set then
         This.Clear;
      else
         This.Set;
      end if;
   end Toggle;

   function Function_Select
     (Self : GPIO_Port; Index : Pin_Index) return FSEL is
      Elements : constant Integer := Integer (GPFSEL'Last);

      Register : GPFSEL_Index := GPFSEL_Index (Integer (Index) / Elements);
      Field    : FSEL_Index   := FSEL_Index (Integer (Index) mod Elements);
   begin
      return Self.Function_Select_Registers (Register) (Field);
   end Function_Select;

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
