--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Chip_Reset: how to restart the chip. RISC-V has no common way, so
--  the body belongs to the support crate.

pragma Restrictions (No_Elaboration_Code);

package System.Chip_Reset with SPARK_Mode is
   pragma Preelaborate;

   procedure Request
     with Global => null, Always_Terminates;
   --  Asks for a reset. It may return before the reset happens.

end System.Chip_Reset;
