with Fault_Reports;

package Tca_Faults is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";

   procedure Start;
   --  Timer A overflows, and nobody handles its interrupt

end Tca_Faults;
