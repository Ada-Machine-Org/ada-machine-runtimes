--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  This is the version for the RP2040

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.RP2_Chip.Registers;

package body System.RP2_Chip
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.CLOCKS_CLK_PERI_CTRL, Registers.CLOCKS_CLK_USB_CTRL,
            Registers.CLOCKS_CLK_USB_DIV, Registers.CLOCKS_CLK_ADC_CTRL,
            Registers.CLOCKS_CLK_ADC_DIV, Registers.CLOCKS_CLK_RTC_CTRL,
            Registers.CLOCKS_CLK_RTC_DIV, Registers.WATCHDOG_TICK,
            Registers.VREG_AND_CHIP_RESET_VREG))
is
   use Registers;

   Undivided : constant Unsigned_32 := 2 ** CLOCKS_CLK_USB_DIV_INT_Shift;
   --  A clock divider of one; the field is at the same place in all of them

   Enable : constant Unsigned_32 := CLOCKS_CLK_PERI_CTRL_ENABLE;
   --  Every clock below has it here; the source is the first of its list

   -------------------
   -- Raise_Voltage --
   -------------------

   procedure Raise_Voltage is
      Value : Unsigned_32;

      VSEL_1V15 : constant Unsigned_32 :=
        12 * 2 ** VREG_AND_CHIP_RESET_VREG_VSEL_Shift;
   begin
      Value := VREG_AND_CHIP_RESET_VREG;
      if (Value and VREG_AND_CHIP_RESET_VREG_VSEL) < VSEL_1V15 then
         VREG_AND_CHIP_RESET_VREG :=
           (Value and not VREG_AND_CHIP_RESET_VREG_VSEL) or VSEL_1V15;
      end if;
   end Raise_Voltage;

   -----------------
   -- Start_Ticks --
   -----------------

   procedure Start_Ticks is
   begin
      --  The timer and the watchdog share this one

      WATCHDOG_TICK := XOSC_MHz + WATCHDOG_TICK_ENABLE;
   end Start_Ticks;

   -----------------------------
   -- Start_Peripheral_Clocks --
   -----------------------------

   procedure Start_Peripheral_Clocks is
   begin
      CLOCKS_CLK_PERI_CTRL := Enable;             --  clk_sys, no divider
      CLOCKS_CLK_USB_CTRL  := 0;
      CLOCKS_CLK_USB_DIV   := Undivided;
      CLOCKS_CLK_USB_CTRL  := Enable;
      CLOCKS_CLK_ADC_CTRL  := 0;
      CLOCKS_CLK_ADC_DIV   := Undivided;
      CLOCKS_CLK_ADC_CTRL  := Enable;
      CLOCKS_CLK_RTC_CTRL  := 0;
      CLOCKS_CLK_RTC_DIV   := 1024 * Undivided;       --  46 875 Hz
      CLOCKS_CLK_RTC_CTRL  := Enable;
   end Start_Peripheral_Clocks;

end System.RP2_Chip;
