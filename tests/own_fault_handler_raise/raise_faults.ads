with Fault_Reports;

package Raise_Faults is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";

   procedure Stop_Task with No_Return;
   --  For the last chance handler

   Divisor : Integer := 0 with Volatile;

   task Other with Priority => 5;
   task Loser with Priority => 3;

end Raise_Faults;
