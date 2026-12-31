with Fault_Reports;

package Fault_Handler is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";

   procedure Fail with No_Inline;
   --  Calls Read_Nowhere

   procedure Read_Nowhere with No_Inline;

end Fault_Handler;
