--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Fault_Reports for AVR. The processor has no faults, only interrupts
--  without a handler, and does not tell which one it was. So there is nothing
--  to report. An application can still define a handler:
--
--     procedure Handle (Report : Fault_Reports.Report)
--       with Export, Convention => C,
--            External_Name => "__gnat_fault_handler";
--
--  It runs with interrupts disabled. When it returns, the program stops, or
--  restarts with Restart_On_Fault.

package System.Fault_Reports is
   pragma No_Elaboration_Code_All;
   pragma Preelaborate;

   type Report is null record;

end System.Fault_Reports;
