with Fault_Reports;

package Simple_Faults is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";

   procedure Interrupt
     with Export, Convention => C, External_Name => "__irq0_handler";

end Simple_Faults;
