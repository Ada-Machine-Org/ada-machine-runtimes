with Ada.Real_Time;               use Ada.Real_Time;
with Ada.Real_Time.Timing_Events; use Ada.Real_Time.Timing_Events;
with Ada.Text_IO;
with Event_Faults;
with Last_Chance;
pragma Unreferenced (Last_Chance);

procedure Own_Fault_Handler_Event_Test is
begin
   Set_Handler (Event_Faults.Event, Clock + Milliseconds (5),
                Event_Faults.Object.Fails'Access);
   delay until Clock + Milliseconds (50);
   Ada.Text_IO.Put_Line ("still running: main");
end Own_Fault_Handler_Event_Test;
