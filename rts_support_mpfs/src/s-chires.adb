--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Chip_Reset for PolarFire SoC: resets all harts and peripherals

with System.BB.Board_Parameters;
with System.Chip_Reset.Registers;

package body System.Chip_Reset with SPARK_Mode => Off is

   Key : constant := 16#DEAD#;
   --  The value that resets; the SVD has no name for it

   -------------
   -- Request --
   -------------

   procedure Request is
   begin
      if System.BB.Board_Parameters.Is_PolarFire then
         Registers.SYSREG_MSS_RESET_CR := Key;
      end if;
   end Request;

end System.Chip_Reset;
