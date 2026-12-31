with Fault_Reports;

package Instruction_Faults is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";

end Instruction_Faults;
