--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for RP2040 and RP2350, in place of the one for every
--  Cortex-M: the reset request of the processor resets nothing but processors
--  here. USB, DMA and the other core would go on. The watchdog resets the chip,
--  as watchdog_reboot of the pico-sdk does.

with Interfaces;          use Interfaces;
with Rts_Config;
with System.Machine_Code; use System.Machine_Code;
with System.Machine_Reset.Registers;

package body System.Machine_Reset is

   use Registers;

   Watchdog_Resets : constant Unsigned_32 :=
     PSM_WDSEL_All and not (PSM_WDSEL_ROSC or PSM_WDSEL_XOSC);
   --  All but the two oscillators

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      Asm ("cpsid i", Volatile => True);

      if Rts_Config.Restart_On_Fault then
         WATCHDOG_CTRL     := 0;
         WATCHDOG_SCRATCH4 := 0;               --  the boot ROM starts the flash
         PSM_WDSEL         := Watchdog_Resets;
         Asm ("dsb", Volatile => True);
         WATCHDOG_CTRL := WATCHDOG_CTRL_TRIGGER;
      end if;

      --  A debug probe can still read the console

      loop
         Asm ("wfi", Volatile => True);
      end loop;
   end Stop;

end System.Machine_Reset;
