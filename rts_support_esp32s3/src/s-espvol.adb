--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with System.Esp_Voltage.Registers;

package body System.Esp_Voltage with SPARK_Mode is

   use Interfaces;
   use Registers;

   --  All voltages in units of 0.1 mV

   subtype Offset is Integer range -127 .. 127;
   subtype Slope is Integer range 100 .. 300;   --  one step of a setting
   subtype Voltage is Integer range 0 .. 20_000;

   subtype Field_Mask is Unsigned_32 range 1 .. 255;

   function Field
     (Word : Unsigned_32; First : Natural; Mask : Field_Mask) return Natural
   is (Natural (Shift_Right (Word, First) and Mask))
     with Pre  => First <= 31,
          Post => Field'Result <= Natural (Mask);
   --  Mask is for the field at bit 0

   function Signed (Value, Sign : Natural) return Offset is
     (if Value >= Sign then -(Value - Sign) else Value)
     with Pre => Sign <= 128 and then Value < 2 * Sign;
   --  Sign and magnitude

   function Voltage_At
     (At_20 : Voltage; Step : Slope; S : Setting) return Integer
   is (At_20 + Step * (Integer (S) - 20))
     with Pre => At_20 in 7_000 .. 14_000;

   function First_With
     (At_20 : Voltage; Step : Slope; Least : Integer) return Setting
     with Pre  => At_20 in 7_000 .. 14_000,
          Post => First_With'Result in 15 .. 31;
   --  The lowest setting from 15 with at least this voltage, else 31

   ----------------
   -- First_With --
   ----------------

   function First_With
     (At_20 : Voltage; Step : Slope; Least : Integer) return Setting is
   begin
      for S in Setting range 15 .. 30 loop
         if Voltage_At (At_20, Step, S) >= Least then
            return S;
         end if;
      end loop;

      return 31;
   end First_With;

   ---------------
   -- For_Clock --
   ---------------

   function For_Clock (Values : Fuses; MHz : Positive) return Settings is
      Minor : constant Natural := Field
        (Values.SPI_SYS_3, SPI_SYS_3_BLK_VERSION_MINOR_Shift,
         SPI_SYS_3_BLK_VERSION_MINOR
           / 2 ** SPI_SYS_3_BLK_VERSION_MINOR_Shift);
      Major : constant Natural := Field
        (Values.SYS_1_4, 0, SYS_1_4_BLK_VERSION_MAJOR);

      Measured : constant Boolean :=
        Minor = 1 or else Major > 1 or else (Major = 1 and then Minor >= 2);
      --  PVT: from version 1.2 of the eFuse block, and in 0.1

      RTC_Step : constant Slope :=
        198 + Signed
          (Field
             (Values.SPI_SYS_4, SPI_SYS_4_K_RTC_LDO_Shift,
              SPI_SYS_4_K_RTC_LDO / 2 ** SPI_SYS_4_K_RTC_LDO_Shift),
           2 ** 6);
      Digital_Step : constant Slope :=
        211 + Signed
          (Field
             (Values.SPI_SYS_4, SPI_SYS_4_K_DIG_LDO_Shift,
              SPI_SYS_4_K_DIG_LDO / 2 ** SPI_SYS_4_K_DIG_LDO_Shift),
           2 ** 6);
      RTC_At_20 : constant Voltage :=
        10_181
          + 20 * Signed
              (Field (Values.SPI_SYS_5, 0, SPI_SYS_5_V_RTC_DBIAS20_1)
                   * (SPI_SYS_4_V_RTC_DBIAS20
                        / 2 ** SPI_SYS_4_V_RTC_DBIAS20_Shift + 1)
                 + Field
                     (Values.SPI_SYS_4, SPI_SYS_4_V_RTC_DBIAS20_Shift,
                      SPI_SYS_4_V_RTC_DBIAS20
                        / 2 ** SPI_SYS_4_V_RTC_DBIAS20_Shift),
               2 ** 7);
      Digital_At_20 : constant Voltage :=
        10_841
          + 20 * Signed
              (Field
                 (Values.SPI_SYS_5, SPI_SYS_5_V_DIG_DBIAS20_Shift,
                  SPI_SYS_5_V_DIG_DBIAS20
                    / 2 ** SPI_SYS_5_V_DIG_DBIAS20_Shift),
               2 ** 7);

      Least : constant Natural := Field
        (Values.SPI_SYS_5, SPI_SYS_5_DIG_DBIAS_HVT_Shift,
         SPI_SYS_5_DIG_DBIAS_HVT / 2 ** SPI_SYS_5_DIG_DBIAS_HVT_Shift);
      --  With this setting the digital part ran at 240 MHz

      Digital : Setting;
   begin
      if not Measured or else Least = 0 then
         return (if MHz = 240 then (28, 28) else (27, 27));
      end if;

      Digital := Setting
        (Integer'Min
           (Integer (First_With (Digital_At_20, Digital_Step, 13_000)),
            Least + (if MHz = 240 then 3 else 2)));
      --  Not above 1.3 V

      return
        (RTC     => First_With
           (RTC_At_20, RTC_Step,
            Voltage_At (Digital_At_20, Digital_Step, Digital) - 250),
         Digital => Digital);
   end For_Clock;

end System.Esp_Voltage;
