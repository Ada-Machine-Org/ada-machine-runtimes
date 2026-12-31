with Fault_Reports;

package Task_Faults is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";

   Turns : Natural := 0 with Atomic;
   --  Of a task that is more urgent than the one that fails

   task Other with Priority => 5;
   task Loser with Priority => 3;

end Task_Faults;
