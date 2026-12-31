--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters for the ESP8266. Addresses and numbers:
--  components/esp8266/include/esp8266/eagle_soc.h and rom/ets_sys.h of
--  ESP8266_RTOS_SDK, commit 858c7c2.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.Board_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;

   CPU_MHz : constant := (if Cfg.CPU_MHz = 0 then 160 else Cfg.CPU_MHz);

   Main_Clock_Frequency : constant := CPU_MHz * 1_000_000;

   Watchdog_Base : constant := 16#6000_0900#;

   Interrupt_Lines : constant := 14;
   Timer_Line      : constant := 6;   --  CCOMPARE0
   Software_Line   : constant := 7;   --  raised by INTSET
   First_Edge_Line : constant := 8;
   --  This and the lines above it remember an edge; those below it, except
   --  the software line, follow a level

   pragma Compile_Time_Error
     (CPU_MHz not in 80 | 160, "CPU_MHz must be 0, 80 or 160");
   pragma Compile_Time_Error
     (Cfg.Flash_MB not in 1 | 2 | 4 | 8 | 16,
      "Flash_MB must be 1, 2, 4, 8 or 16");
end System.BB.Board_Parameters;
