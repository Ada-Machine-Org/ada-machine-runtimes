--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Faults: what happens after a fault of the processor or an interrupt
--  without a handler. The console gets one line with the exception number and
--  the address of the instruction. Then the handler of the application comes, if
--  it has one (System.Fault_Reports), and the program stops.

with System.Fault_Reports;

package System.Faults is
   pragma Preelaborate;

   subtype Word is System.Fault_Reports.Word;

   procedure Handle (Exception_Number, PC, LR : Word)
     with Export, Convention => C, External_Name => "__gnat_fault",
          No_Return;
   --  Called by the vector table (vectors.S). PC and LR are those of the
   --  interrupted code, or zero if its stack had overflowed. Runs in Thread
   --  mode so that another fault can be taken; on Armv6-M only if the fault did
   --  not come from an interrupt handler.

end System.Faults;
