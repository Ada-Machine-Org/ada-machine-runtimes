with Ada.Real_Time; use Ada.Real_Time;
with Ada.Text_IO;
with Last_Chance;
with Raise_Faults;
pragma Unreferenced (Last_Chance, Raise_Faults);

procedure Own_Fault_Handler_Raise_Test is
begin
   delay until Clock + Milliseconds (100);
   Ada.Text_IO.Put_Line ("still running: main");
end Own_Fault_Handler_Raise_Test;
