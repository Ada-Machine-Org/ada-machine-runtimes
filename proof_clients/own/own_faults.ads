--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Own_Faults: a handler for faults of the processor that can be proved.
--  Runtime: any but AVR, for example light_rp2040.

with Fault_Reports;

package Own_Faults
  with SPARK_Mode
is
   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler",
          Always_Terminates;

end Own_Faults;
