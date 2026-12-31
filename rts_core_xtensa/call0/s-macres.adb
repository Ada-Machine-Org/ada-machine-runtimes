--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for the ESP8266

with Interfaces;                 use Interfaces;
with Rts_Config;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Machine_Code;        use System.Machine_Code;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.Machine_Reset is

   --  Espressif documents no register for a restart, but the watchdog: WDT_*
   --  in components/esp8266/include/esp8266/eagle_soc.h of ESP8266_RTOS_SDK,
   --  commit 858c7c2

   WDT_CTL : Unsigned_32
     with Volatile, Import, Address => To_Address (Watchdog_Base);
   WDT_OP : Unsigned_32
     with Volatile, Import, Address => To_Address (Watchdog_Base + 16#04#);
   WDT_OP_ND : Unsigned_32
     with Volatile, Import, Address => To_Address (Watchdog_Base + 16#08#);
   WDT_RST : Unsigned_32
     with Volatile, Import, Address => To_Address (Watchdog_Base + 16#14#);

   CTL_Enable       : constant := 16#01#;
   CTL_Reset_Length : constant := 16#38#;
   --  All bits set: the longest reset pulse. The response mode, bits 1 and 2,
   --  is 0: an interrupt after WDT_OP, which is masked here, and the reset
   --  after WDT_OP_ND.
   Feed_Value       : constant := 16#73#;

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
         WDT_CTL   := CTL_Reset_Length;
         WDT_CTL   := CTL_Reset_Length or CTL_Enable;
         WDT_RST   := Feed_Value;
         Asm ("memw", Volatile => True);
      end if;

      --  A debug probe can still read the console

      loop
         Asm ("nop", Volatile => True);
      end loop;
   end Stop;

end System.Machine_Reset;
