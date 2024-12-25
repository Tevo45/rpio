with GNATCOLL.Mmap; use GNATCOLL.Mmap;
with HAL.GPIO;

with System.Address_To_Access_Conversions;

package RPIO is
   type Driver is tagged limited private;

   function Make_Driver (Device_Path : String := "/dev/gpiomem") return Driver;

   type Pin_Index is range 0 .. 53;
   type Pin_Indexes is array (Pin_Index range <>) of Pin_Index;

   subtype Capability is HAL.GPIO.Capability;
   subtype GPIO_Mode is HAL.GPIO.GPIO_Mode;
   subtype GPIO_Config_Mode is HAL.GPIO.GPIO_Config_Mode;
   subtype GPIO_Pull_Resistor is HAL.GPIO.GPIO_Pull_Resistor;

   type GPIO_Point is new HAL.GPIO.GPIO_Point with private;

   function Pin
     (Self : aliased in out Driver'Class; Index : Pin_Index) return GPIO_Point;

   overriding function Support
     (This : GPIO_Point; Capa : Capability) return Boolean;

   overriding function Mode
     (This : GPIO_Point) return GPIO_Mode;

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
   --  GPIO Function Select
   type FSEL is (Input, Output, Alt_0, Alt_1, Alt_2, Alt_3, Alt_4, Alt_5);
   for FSEL use
     (Input  => 2#000#,
      Output => 2#001#,
      Alt_0  => 2#010#,
      Alt_1  => 2#011#,
      Alt_2  => 2#100#,
      Alt_3  => 2#101#,
      Alt_4  => 2#110#,
      Alt_5  => 2#111#);

   --  GPIO Function Select Register
   type FSEL_Index is range 0 .. 9;
   type GPFSEL is array (FSEL_Index) of FSEL
     with Component_Size => 3, Size => 32;

   type GPFSEL_Index is range 0 .. 5;
   type GPFSEL_Registers is array (GPFSEL_Index) of GPFSEL
     with Component_Size => 32, Size => 32*6;

   --
   type Flag_Register is array (Pin_Index) of Boolean
     with Component_Size => 1, Size => 64;

   --  GPIO Pin Output Set Register
   type GPSET is new Flag_Register;

   --  GPIO Pin Output Clear Register
   type GPCLR is new Flag_Register;

   --  GPIO Pin Level Register
   type GPLEV is new Flag_Register;

   --  GPIO Pull-up/down Register
   type PUD is (Off, Pull_Down, Pull_Up, Reserved)
     with Size => 32;

   for PUD use
     (Off       => 2#00#,
      Pull_Down => 2#01#,
      Pull_Up   => 2#10#,
      Reserved  => 2#11#);

   subtype GPPUD is PUD;

   --  GPIO Pull-up/down Clock Registers
   type GPPUDCLK is new Flag_Register;

   --  The GPIO itself
   type GPIO_Port is record
      Function_Select_Registers : GPFSEL_Registers;
      Pin_Output_Set            : GPSET;
      Pin_Output_Clear          : GPCLR;
      Pin_Level                 : GPLEV;
      Pull_Resistor_Mode        : GPPUD;
      Pull_Resistor_Clock       : GPPUDCLK;
   end record;

   for GPIO_Port use record
      Function_Select_Registers at 16#00# range 0 .. 32*6 - 1;
      Pin_Output_Set            at 16#1C# range 0 .. 63;
      Pin_Output_Clear          at 16#28# range 0 .. 63;
      Pin_Level                 at 16#34# range 0 .. 63;
      Pull_Resistor_Mode        at 16#94# range 0 .. 31;
      Pull_Resistor_Clock       at 16#98# range 0 .. 63;
   end record;

   procedure Function_Select_Index
     (Index    : Pin_Index;
      Register : out GPFSEL_Index;
      Field    : out FSEL_Index)
     with Inline => True;

   procedure Set (Self : in out GPIO_Port; Index : Pin_Index);
   procedure Clear (Self : in out GPIO_Port; Index : Pin_Index);

   function Test (Self : GPIO_Port; Index : Pin_Index) return Boolean;

   procedure Pull_Resistor_Mode
     (Self : in out GPIO_Port; Indexes : Pin_Indexes; Mode : PUD);

   --  It'd be fun if I could use an address declaration directly on the record
   --  field, rather than having to create an access.
   package Port_Conversion is new System.Address_To_Access_Conversions
     (GPIO_Port);

   subtype GPIO_Port_Access is Port_Conversion.Object_Pointer;

   type GPIO_Pull_Resistor_Modes is array (Pin_Index) of GPIO_Pull_Resistor;

   type Driver is tagged limited record
      Region        : Mapped_Region;
      Port          : GPIO_Port_Access;
      --  The BCM2835 doesn't let us query the resistor pull up/down state, so
      --  we need to bookkeep it ourselves (and hope nobody needs it /before/
      --  setting a mode!)
      Resistor_Mode : GPIO_Pull_Resistor_Modes := (others => HAL.GPIO.Floating);
   end record;

   type GPIO_Point is new HAL.GPIO.GPIO_Point with record
      Parent : access Driver;
      Index  : Pin_Index;
   end record;
end RPIO;
