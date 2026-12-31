--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Chip_Reset for PolarFire SoC: resets all harts and peripherals

with Interfaces;              use Interfaces;
with System.BB.Board_Parameters;
with System.Storage_Elements; use System.Storage_Elements;

package body System.Chip_Reset with SPARK_Mode => Off is

   MSS_RESET_CR : Unsigned_32
     with Volatile, Import, Address => To_Address (16#2000_2018#);

   -------------
   -- Request --
   -------------

   procedure Request is
   begin
      if System.BB.Board_Parameters.Is_PolarFire then
         MSS_RESET_CR := 16#DEAD#;
      end if;
   end Request;

end System.Chip_Reset;
