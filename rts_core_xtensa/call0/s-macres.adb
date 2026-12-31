--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for the ESP8266

with Interfaces;          use Interfaces;
with Rts_Config;
with System.Machine_Code; use System.Machine_Code;
with System.Machine_Reset.Registers;

package body System.Machine_Reset is

   use Registers;

   --  Espressif documents no register for a restart, but the watchdog. The
   --  response mode is 0: an interrupt after WDT_OP, which is masked here, and
   --  the reset after WDT_OP_ND.

   Longest_Reset : constant Unsigned_32 := WDT_CTL_RESET_LENGTH;
   Feed_Value    : constant := 16#73#;

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      Asm ("rsil a8, 15", Clobber => "a8", Volatile => True);

      if Rts_Config.Restart_On_Fault then
         WDT_CTL   := 0;
         WDT_OP    := 1;
         WDT_OP_ND := 1;
         WDT_CTL   := Longest_Reset;
         WDT_CTL   := Longest_Reset or WDT_CTL_ENABLE;
         WDT_RST   := Feed_Value;
         Asm ("memw", Volatile => True);
      end if;

      --  A debug probe can still read the console

      loop
         Asm ("nop", Volatile => True);
      end loop;
   end Stop;

end System.Machine_Reset;
