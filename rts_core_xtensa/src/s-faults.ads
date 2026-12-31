--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Faults: what happens after a fault of the processor or an interrupt
--  without a handler. The console gets one line. Then the handler of the
--  application comes, if it has one (System.Fault_Reports), and the program stops.

with System.Fault_Reports;

package System.Faults is
   pragma Preelaborate;

   subtype Word is System.Fault_Reports.Word;

   procedure Handle (Vector, Cause, PC, Address, PS, LR : Word)
     with Export, Convention => C, External_Name => "__gnat_fault",
          No_Return;
   --  Called by trap.S.
   --
   --  Vector   9 for a fault of the program, 10 for a fault in the interrupt
   --           entry (often a stack overflow), 1 .. 3 for an interrupt without
   --           a handler, others see trap.S
   --  Cause    EXCCAUSE: 0 illegal instruction, 2 fetch and 3 load or store
   --           error, 6 division by zero, 9 alignment, 20 fetch, 28 load and
   --           29 store where nothing is or that is not allowed
   --  PC       the instruction
   --  Address  EXCVADDR, the data address of a load or store fault. For an
   --           interrupt without a handler: bit n is set for processor line n
   --  LR       register a0: the caller, if the function has not called another
   --           one yet

end System.Faults;
