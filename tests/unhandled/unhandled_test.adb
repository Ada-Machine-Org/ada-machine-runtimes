with Ada.Real_Time;               use Ada.Real_Time;
with Ada.Real_Time.Timing_Events;
with Ada.Text_IO;
with Unhandled_Task;

procedure Unhandled_Test is
begin
   Ada.Text_IO.Put_Line ("main is alive");

   --  An interrupt that comes after the end of the program

   Ada.Real_Time.Timing_Events.Set_Handler
     (Unhandled_Task.Event, Clock + Milliseconds (100),
      Unhandled_Task.Object.Handler'Access);
   delay until Clock + Milliseconds (200);
   Ada.Text_IO.Put_Line ("main is still alive");
end Unhandled_Test;
