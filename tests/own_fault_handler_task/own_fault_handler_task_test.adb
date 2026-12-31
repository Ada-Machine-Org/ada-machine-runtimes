with Ada.Real_Time; use Ada.Real_Time;
with Ada.Text_IO;
with Task_Faults;
pragma Unreferenced (Task_Faults);

procedure Own_Fault_Handler_Task_Test is
begin
   delay until Clock + Milliseconds (200);
   Ada.Text_IO.Put_Line ("still running: main");
end Own_Fault_Handler_Task_Test;
