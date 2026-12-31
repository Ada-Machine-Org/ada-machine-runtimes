--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Fault_Default: the handler for faults of the processor if the
--  application has none. The linker takes it from the library only then. It is
--  weak for the case that it finds this one first, in the library of the
--  runtime, and the one of the application in a library after it.

with System.Fault_Reports;

package System.Fault_Default is
   pragma No_Elaboration_Code_All;
   pragma Preelaborate;

   procedure Handle (Report : System.Fault_Reports.Report)
     with Export, Convention => C, External_Name => "__gnat_fault_handler";
   pragma Weak_External (Handle);
   --  Does nothing: the caller stops the program

end System.Fault_Default;
