--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with System.Fault_Reports;
with System.Machine_Reset;

package body System.Fault_Handling is

   procedure Application_Handler (Report : System.Fault_Reports.Report)
     with Import, Convention => C, External_Name => "__gnat_fault_handler";

   Nothing : constant System.Fault_Reports.Report := (null record);
   --  At library level: a local one would need a stack frame

   ------------
   -- Finish --
   ------------

   procedure Finish is
   begin
      Application_Handler (Nothing);
      System.Machine_Reset.Stop;
   end Finish;

end System.Fault_Handling;
