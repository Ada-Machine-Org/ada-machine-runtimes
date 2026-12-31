--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  This is the version for the RP2350

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.RP2_Chip.Registers;

package body System.RP2_Chip
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.CLOCKS_CLK_PERI_CTRL, Registers.CLOCKS_CLK_PERI_DIV,
            Registers.CLOCKS_CLK_HSTX_CTRL, Registers.CLOCKS_CLK_HSTX_DIV,
            Registers.CLOCKS_CLK_USB_CTRL, Registers.CLOCKS_CLK_USB_DIV,
            Registers.CLOCKS_CLK_ADC_CTRL, Registers.CLOCKS_CLK_ADC_DIV,
            Registers.TICKS_PROC0_CTRL, Registers.TICKS_PROC0_CYCLES,
            Registers.TICKS_PROC1_CTRL, Registers.TICKS_PROC1_CYCLES,
            Registers.TICKS_TIMER0_CTRL, Registers.TICKS_TIMER0_CYCLES,
            Registers.TICKS_TIMER1_CTRL, Registers.TICKS_TIMER1_CYCLES,
            Registers.TICKS_WATCHDOG_CTRL, Registers.TICKS_WATCHDOG_CYCLES))
is
   use Registers;

   Undivided : constant Unsigned_32 := 2 ** CLOCKS_CLK_PERI_DIV_INT_Shift;
   --  A clock divider of one; the field is at the same place in all of them

   Enable : constant Unsigned_32 := CLOCKS_CLK_PERI_CTRL_ENABLE;
   --  Every clock below has it here; the source is the first of its list

   -------------------
   -- Raise_Voltage --
   -------------------

   procedure Raise_Voltage is null;

   -----------------
   -- Start_Ticks --
   -----------------

   procedure Start_Ticks is
   begin
      --  The number of cycles may only change while the generator is off

      TICKS_PROC0_CTRL      := 0;
      TICKS_PROC0_CYCLES    := XOSC_MHz;
      TICKS_PROC0_CTRL      := TICKS_PROC0_CTRL_ENABLE;
      TICKS_PROC1_CTRL      := 0;
      TICKS_PROC1_CYCLES    := XOSC_MHz;
      TICKS_PROC1_CTRL      := TICKS_PROC1_CTRL_ENABLE;
      TICKS_TIMER0_CTRL     := 0;
      TICKS_TIMER0_CYCLES   := XOSC_MHz;
      TICKS_TIMER0_CTRL     := TICKS_TIMER0_CTRL_ENABLE;
      TICKS_TIMER1_CTRL     := 0;
      TICKS_TIMER1_CYCLES   := XOSC_MHz;
      TICKS_TIMER1_CTRL     := TICKS_TIMER1_CTRL_ENABLE;
      TICKS_WATCHDOG_CTRL   := 0;
      TICKS_WATCHDOG_CYCLES := XOSC_MHz;
      TICKS_WATCHDOG_CTRL   := TICKS_WATCHDOG_CTRL_ENABLE;
   end Start_Ticks;

   -----------------------------
   -- Start_Peripheral_Clocks --
   -----------------------------

   procedure Start_Peripheral_Clocks is
   begin
      CLOCKS_CLK_PERI_CTRL := 0;
      CLOCKS_CLK_PERI_DIV  := Undivided;
      CLOCKS_CLK_PERI_CTRL := Enable;
      CLOCKS_CLK_HSTX_CTRL := 0;
      CLOCKS_CLK_HSTX_DIV  := Undivided;
      CLOCKS_CLK_HSTX_CTRL := Enable;
      CLOCKS_CLK_USB_CTRL  := 0;
      CLOCKS_CLK_USB_DIV   := Undivided;
      CLOCKS_CLK_USB_CTRL  := Enable;
      CLOCKS_CLK_ADC_CTRL  := 0;
      CLOCKS_CLK_ADC_DIV   := Undivided;
      CLOCKS_CLK_ADC_CTRL  := Enable;
   end Start_Peripheral_Clocks;

end System.RP2_Chip;
