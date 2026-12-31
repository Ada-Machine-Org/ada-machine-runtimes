--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: limits of the SAMD51 and SAME5x, data sheet
--  DS60001507

pragma Restrictions (No_Elaboration_Code);

package System.BB.MCU_Parameters is
   pragma Pure;

   Number_Of_Interrupts : constant := 136;
   --  The highest number. RTS_IRQ_COUNT in the family file is one more.

   Max_CPU  : constant := 120;
   Min_DPLL : constant := 96;
   Max_DPLL : constant := 200;
   --  In MHz

end System.BB.MCU_Parameters;
