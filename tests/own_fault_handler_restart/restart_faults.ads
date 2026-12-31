with Fault_Reports;
with Interfaces;

package Restart_Faults is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";

   procedure Fail with No_Inline;

   Runs : Interfaces.Unsigned_32 with Volatile;
   pragma Linker_Section (Runs, ".noinit.runs");
   --  A restart does not clear it

   First  : constant := 16#5AFE_0001#;
   Second : constant := 16#5AFE_0002#;
   Last   : constant := 16#5AFE_0003#;

end Restart_Faults;
