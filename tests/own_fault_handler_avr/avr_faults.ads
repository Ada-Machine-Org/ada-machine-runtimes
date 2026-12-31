with Fault_Reports;

package Avr_Faults is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";

   procedure Start;
   --  Timer 1 overflows, and nobody handles its interrupt

end Avr_Faults;
