--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for RP2040 and RP2350, in place of the one for every
--  Cortex-M: the reset request of the processor resets nothing but processors
--  here. USB, DMA and the other core would go on. The watchdog resets the chip,
--  as watchdog_reboot of the pico-sdk does.

with Interfaces;               use Interfaces;
with Rts_Config;
with System.BB.MCU_Parameters; use System.BB.MCU_Parameters;
with System.Machine_Code;      use System.Machine_Code;
with System.Storage_Elements;  use System.Storage_Elements;

package body System.Machine_Reset is

   Watchdog_Ctrl : Unsigned_32
     with Volatile, Import, Address => To_Address (Watchdog_Base);
   Scratch_4     : Unsigned_32
     with Volatile, Import, Address => To_Address (Watchdog_Base + 16#1C#);
   PSM_WDSEL     : Unsigned_32
     with Volatile, Import, Address => To_Address (PSM_Base + 16#08#);

   Trigger : constant := 2 ** 31;

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      Asm ("cpsid i", Volatile => True);

      if Rts_Config.Restart_On_Fault then
         Watchdog_Ctrl := 0;
         Scratch_4     := 0;               --  the boot ROM starts the flash
         PSM_WDSEL     := Watchdog_Resets;
         Asm ("dsb", Volatile => True);
         Watchdog_Ctrl := Trigger;
      end if;

      --  A debug probe can still read the console

      loop
         Asm ("wfi", Volatile => True);
      end loop;
   end Stop;

end System.Machine_Reset;
