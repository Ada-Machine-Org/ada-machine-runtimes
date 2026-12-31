--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Faults: what happens after an interrupt without a handler. The
--  console gets a line. Then the handler of the application comes, if it has one
--  (System.Fault_Reports), and the program stops. AVR has no exceptions for
--  wrong addresses or instructions.

package System.Faults is
   pragma Preelaborate;

   procedure Handle
     with Export, Convention => C, External_Name => "__gnat_fault",
          No_Return;
   --  Called by the vector table (startup.S)

end System.Faults;
