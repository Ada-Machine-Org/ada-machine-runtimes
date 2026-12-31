--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Ada.Interrupts.Names for a test: only the interrupt that the test raises

package Ada.Interrupts.Names is

   --  All identifiers in this unit are implementation defined

   pragma Implementation_Defined;

   Spare_Interrupt : constant Interrupt_ID := 91;

end Ada.Interrupts.Names;
