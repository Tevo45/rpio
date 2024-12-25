with Ada.Text_IO; use Ada.Text_IO;

with RPIO;

procedure Main is
   Driver : RPIO.Driver := RPIO.Make_Driver;
begin
   Put_Line ("Hello from RPIO!");
end Main;
