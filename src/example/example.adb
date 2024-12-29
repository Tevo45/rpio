with Ada.Text_IO; use Ada.Text_IO;

with RPIO;
with HAL.GPIO;

procedure Example is
   use HAL.GPIO;

   Driver : RPIO.Driver := RPIO.Make_Driver;
begin
   for I in RPIO.Pin_Index loop
      declare
         Pin : RPIO.GPIO_Point := Driver.Pin (I);
      begin
         Put ("Pin ");
         Put (I'Image);
         Put (" is ");
         Put (Pin.Set'Image);
         Put (" (");
         Put (Pin.Mode'Image);
         Put (")");
         New_Line;
      end;
   end loop;

   declare
      LED : RPIO.GPIO_Point := Driver.Pin (17);
   begin
      LED.Set_Mode (HAL.GPIO.Output);
      loop
         Put ("LED is "); Put (LED.Set'Image); New_Line;
         delay 2.0;
         LED.Toggle;
      end loop;
   end;
end Example;
