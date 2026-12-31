--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Esp_Voltage: settings of the two regulators of the ESP32-S3 for a
--  processor clock, from what Espressif has measured on this chip and written
--  into its eFuses. The arithmetic is that of rtc_set_stored_dbias in
--  components/esp_hw_support/port/esp32s3/rtc_init.c of ESP-IDF, commit
--  30aaf64, the constants are in include/soc/rtc.h beside it.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;

package System.Esp_Voltage with Pure, SPARK_Mode is

   type Setting is range 0 .. 31;

   type Settings is record
      RTC, Digital : Setting;
   end record;

   type Fuses is record
      SPI_SYS_3 : Interfaces.Unsigned_32;   --  EFUSE_RD_MAC_SPI_SYS_3_REG
      SPI_SYS_4 : Interfaces.Unsigned_32;
      SPI_SYS_5 : Interfaces.Unsigned_32;
      SYS_1_4   : Interfaces.Unsigned_32;   --  EFUSE_RD_SYS_PART1_DATA4_REG
   end record;

   function For_Clock (Values : Fuses; MHz : Positive) return Settings
     with Pre => MHz <= 240;

end System.Esp_Voltage;
