with Ada.Real_Time; use Ada.Real_Time;
with Ada.Text_IO;
with Task_Handler;

procedure Own_Handler_Test is
begin
   delay until Clock + Milliseconds (100);
   Ada.Text_IO.Put_Line ("main goes on");
   Task_Handler.Work;
   Ada.Text_IO.Put_Line ("after");
end Own_Handler_Test;
