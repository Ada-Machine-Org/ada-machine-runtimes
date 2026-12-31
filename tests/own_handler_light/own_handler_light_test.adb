with Ada.Real_Time; use Ada.Real_Time;
with Ada.Text_IO;
with Light_Handler;

procedure Own_Handler_Light_Test is
begin
   delay until Clock + Milliseconds (100);
   Ada.Text_IO.Put_Line ("main goes on");
   Ada.Text_IO.Put_Line (Integer'Image (10 / Light_Handler.Divisor));
   Ada.Text_IO.Put_Line ("after the error in main");
end Own_Handler_Light_Test;
