--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Chip_Reset for the ESP32-C3: as after power-up, with the boot ROM

with Interfaces; use Interfaces;
with System.Chip_Reset.Registers;

package body System.Chip_Reset with SPARK_Mode => Off is

   use Registers;

   -------------
   -- Request --
   -------------

   procedure Request is
   begin
      RTC_CNTL_OPTIONS0 := RTC_CNTL_OPTIONS0 or RTC_CNTL_OPTIONS0_SW_SYS_RST;
   end Request;

end System.Chip_Reset;
