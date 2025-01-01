with Ada.Finalization; use Ada.Finalization;

with HAL.GPIO;

with System.Address_To_Access_Conversions;
with System;

package RPIO is
   type Driver is tagged limited private;

   type File_Offset is new Long_Integer;

   function Make_Driver (Address : System.Address) return Driver;

   function Make_Driver
     (Device_Path : String := "/dev/gpiomem";
      Offset      : File_Offset := 0) return Driver;

   type Pin_Index is range 0 .. 53;
   type Pin_Indexes is array (Pin_Index range <>) of Pin_Index;

   subtype Capability is HAL.GPIO.Capability;
   subtype GPIO_Mode is HAL.GPIO.GPIO_Mode;
   subtype GPIO_Config_Mode is HAL.GPIO.GPIO_Config_Mode;
   subtype GPIO_Pull_Resistor is HAL.GPIO.GPIO_Pull_Resistor;

   type GPIO_Point is new HAL.GPIO.GPIO_Point with private;

   type Function_Select is
     (Input, Output, Alt_5, Alt_4, Alt_0, Alt_1, Alt_2, Alt_3);

   function Pin
     (Self : aliased in out Driver'Class; Index : Pin_Index) return GPIO_Point;

   function Index (This : GPIO_Point) return Pin_Index;

   overriding function Support
     (This : GPIO_Point; Capa : Capability) return Boolean;

   function Mode
     (This : GPIO_Point) return Function_Select;

   overriding function Mode
     (This : GPIO_Point) return GPIO_Mode;

   procedure Set_Mode
     (This : in out GPIO_Point; Mode : Function_Select);

   overriding procedure Set_Mode
     (This : in out GPIO_Point; Mode : GPIO_Config_Mode);

   overriding function Pull_Resistor
     (This : GPIO_Point) return GPIO_Pull_Resistor;

   overriding procedure Set_Pull_Resistor
     (This : in out GPIO_Point; Pull : GPIO_Pull_Resistor);

   overriding function Set (This : GPIO_Point) return Boolean;
   overriding procedure Set (This : in out GPIO_Point);
   overriding procedure Clear (This : in out GPIO_Point);
   overriding procedure Toggle (This : in out GPIO_Point);
private
   -- Function Select
   for Function_Select use
     (Input  => 2#000#,
      Output => 2#001#,
      Alt_5  => 2#010#,
      Alt_4  => 2#011#,
      Alt_0  => 2#100#,
      Alt_1  => 2#101#,
      Alt_2  => 2#110#,
      Alt_3  => 2#111#);

   type Function_Select_Index is range 0 .. 9;
   type Function_Select_Register is
     array (Function_Select_Index) of Function_Select
     with Component_Size => 3, Size => 32;

   type Function_Select_Register_Index is range 0 .. 5;
   type Function_Select_Register_Set is
     array (Function_Select_Register_Index) of Function_Select_Register;

   procedure To_Function_Select_Index
     (Index    : Pin_Index;
      Register : out Function_Select_Register_Index;
      Field    : out Function_Select_Index)
     with Inline => True;

   function Peek
     (Set   : Function_Select_Register_Set;
      Index : Pin_Index) return Function_Select
     with Inline => True;

   procedure Poke
     (Set   : in out Function_Select_Register_Set;
      Index : Pin_Index;
      Value : Function_Select)
     with Inline => True;

   --  Flag Registers
   --  Unfortunately, I cannot define this as an array of bits because I cannot
   --  tell GNAT not to read from the write-only registers, which kills the GPIO
   type Flag_Index is range 0 .. 31;
   type Flag_Register is mod 2**32
     with Size => 32;

   pragma Provide_Shift_Operators (Flag_Register);

   type Flag_Register_Index is
     range 0 .. (Pin_Index'Last - Pin_Index'First) / Flag_Register'Size;
   type Flag_Register_Set is array (Flag_Register_Index) of Flag_Register;

   procedure To_Flag_Index
     (Index    : Pin_Index;
      Register : out Flag_Register_Index;
      Flag     : out Flag_Index)
     with Inline => True;

   function Mask (N : Flag_Index) return Flag_Register
     with Inline => True;

   function Peek
     (Set : Flag_Register_Set;
      Index : Pin_Index) return Boolean
     with Inline => True;

   procedure Poke
     (Set : in out Flag_Register_Set;
      Index : Pin_Index;
      Value : Boolean)
     with Inline => True;

   --
   type Pull_Resistor_Mode is (Off, Pull_Down, Pull_Up, Reserved)
     with Size => 32;

   for Pull_Resistor_Mode use
     (Off       => 2#00#,
      Pull_Down => 2#01#,
      Pull_Up   => 2#10#,
      Reserved  => 2#11#);

   --
   type GPIO_Port is record
      GPFSEL   : Function_Select_Register_Set;
      GPSET    : Flag_Register_Set; -- Pin Output Set
      GPCLR    : Flag_Register_Set; -- Pin Output Clear
      GPLEV    : Flag_Register_Set; -- Pin Level
      GPPUD    : Pull_Resistor_Mode;
      GPPUDCLK : Flag_Register_Set; -- Pull up/down Clock
   end record;

   for GPIO_Port use record
      GPFSEL at 16#00# range 0 .. 32*6 - 1;
      GPSET  at 16#1C# range 0 .. 63;
      GPCLR  at 16#28# range 0 .. 63;
      GPLEV  at 16#34# range 0 .. 63;
   end record;

   procedure Set (Self : in out GPIO_Port; Index : Pin_Index);
   procedure Clear (Self : in out GPIO_Port; Index : Pin_Index);

   function Test (Self : GPIO_Port; Index : Pin_Index) return Boolean;

   procedure Set_Pull_Resistor
     (Self    : in out GPIO_Port;
      Indexes : Pin_Indexes;
      Mode    : Pull_Resistor_Mode);

   --  It'd be fun if I could use an address declaration directly on the record
   --  field, rather than having to create an access.
   package Port_Conversion is new System.Address_To_Access_Conversions
     (GPIO_Port);

   subtype GPIO_Port_Access is Port_Conversion.Object_Pointer;

   type GPIO_Pull_Resistor_Modes is array (Pin_Index) of GPIO_Pull_Resistor;

   type Driver is limited new Limited_Controlled with record
      Port          : GPIO_Port_Access;
      --  The BCM2835 doesn't let us query the resistor pull up/down state, so
      --  we need to bookkeep it ourselves (and hope nobody needs it /before/
      --  setting a mode!)
      Resistor_Mode : GPIO_Pull_Resistor_Modes := (others => HAL.GPIO.Floating);
   end record;

   overriding procedure Finalize (E : in out Driver);

   type GPIO_Point is new HAL.GPIO.GPIO_Point with record
      Parent : access Driver;
      Index  : Pin_Index;
   end record;
end RPIO;
