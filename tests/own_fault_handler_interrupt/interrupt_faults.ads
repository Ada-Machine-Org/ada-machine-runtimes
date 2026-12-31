with Ada.Real_Time.Timing_Events; use Ada.Real_Time.Timing_Events;
with Fault_Reports;
with System;

package Interrupt_Faults is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";

   Event : Timing_Event;

   protected Object
     with Interrupt_Priority => System.Interrupt_Priority'Last
   is
      procedure Fails (Event : in out Timing_Event);
   end Object;

end Interrupt_Faults;
