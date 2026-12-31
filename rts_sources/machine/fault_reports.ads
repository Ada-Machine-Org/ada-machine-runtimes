--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Fault_Reports: the name for applications, since the compiler warns of units
--  below System. An application defines its handler for faults of the processor
--  with
--
--     procedure Handle (Report : Fault_Reports.Report)
--       with Export, Convention => C,
--            External_Name => "__gnat_fault_handler";
--
--  See s-faurep.ads for when it runs, and what is in a report.

with System.Fault_Reports;

package Fault_Reports renames System.Fault_Reports;
