--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  This is the version for the RP2040

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.BB.MCU_Parameters;   use System.BB.MCU_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.RP2_Chip
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Peri_Ctrl, USB_Ctrl, USB_Div, ADC_Ctrl,
            ADC_Div, RTC_Ctrl, RTC_Div, Watchdog_Tick,
            Regulator))
is

   Peri_Ctrl     : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#48#);
   USB_Ctrl      : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#54#);
   USB_Div       : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#58#);
   ADC_Ctrl      : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#60#);
   ADC_Div       : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#64#);
   RTC_Ctrl      : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#6C#);
   RTC_Div       : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#70#);
   Watchdog_Tick : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (16#4005_802C#);
   Regulator     : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (16#4006_4000#);

   Enable : constant := 2 ** 11;
   --  Every clock below has it here; the source is the first of its list

   -------------------
   -- Raise_Voltage --
   -------------------

   procedure Raise_Voltage is
      Value : Unsigned_32;
      VSEL_Mask : constant := 16#F0#;
      VSEL_1V15 : constant := 16#C0#;
   begin
      Value := Regulator;
      if (Value and VSEL_Mask) < VSEL_1V15 then
         Regulator := (Value and not VSEL_Mask) or VSEL_1V15;
      end if;
   end Raise_Voltage;

   -----------------
   -- Start_Ticks --
   -----------------

   procedure Start_Ticks is
      Tick_Enable : constant := 2 ** 9;
   begin
      --  The timer and the watchdog share this one

      Watchdog_Tick := XOSC_MHz + Tick_Enable;
   end Start_Ticks;

   -----------------------------
   -- Start_Peripheral_Clocks --
   -----------------------------

   procedure Start_Peripheral_Clocks is
   begin
      Peri_Ctrl := Enable;                 --  clk_sys, no divider
      USB_Ctrl  := 0;
      USB_Div   := Undivided;
      USB_Ctrl  := Enable;
      ADC_Ctrl  := 0;
      ADC_Div   := Undivided;
      ADC_Ctrl  := Enable;
      RTC_Ctrl  := 0;
      RTC_Div   := 1024 * Undivided;       --  46 875 Hz
      RTC_Ctrl  := Enable;
   end Start_Peripheral_Clocks;

end System.RP2_Chip;
