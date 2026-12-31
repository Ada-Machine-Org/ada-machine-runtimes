with Ada.Real_Time.Timing_Events; use Ada.Real_Time.Timing_Events;
with Fault_Reports;
with System;

package Event_Faults is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";
   --  Checks the place, then divides by zero

   procedure Stop_Task with No_Return;
   --  What the last chance handler does

   Event : Timing_Event;

   protected Object
     with Interrupt_Priority => System.Interrupt_Priority'Last
   is
      procedure Fails (Event : in out Timing_Event);
   end Object;

end Event_Faults;
