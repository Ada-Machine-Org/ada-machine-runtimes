--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Ada.Interrupts.Names for the MPS2 boards of QEMU: only what the tests need

package Ada.Interrupts.Names is

   --  All identifiers in this unit are implementation defined

   pragma Implementation_Defined;

   Software_Interrupt : constant Interrupt_ID := 31;
   --  No device of the board uses it

end Ada.Interrupts.Names;
