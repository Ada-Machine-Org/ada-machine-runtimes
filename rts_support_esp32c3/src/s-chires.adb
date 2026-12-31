--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Chip_Reset for the ESP32-C3: as after power-up, with the boot ROM

with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body System.Chip_Reset with SPARK_Mode => Off is

   RTC_OPTIONS0 : Unsigned_32
     with Volatile, Import, Address => To_Address (16#6000_8000#);

   SW_SYS_RST : constant := 2 ** 31;

   -------------
   -- Request --
   -------------

   procedure Request is
   begin
      RTC_OPTIONS0 := RTC_OPTIONS0 or SW_SYS_RST;
   end Request;

end System.Chip_Reset;
