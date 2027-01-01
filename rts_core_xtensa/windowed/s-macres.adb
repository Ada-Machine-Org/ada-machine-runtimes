--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for ESP32 and ESP32-S3

with Interfaces;                 use Interfaces;
with Rts_Config;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Machine_Code;        use System.Machine_Code;
with System.Machine_Reset.Registers;

package body System.Machine_Reset is

   use Registers;

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      Asm ("rsil a8, 15", Clobber => "a8", Volatile => True);

      if Rts_Config.Restart_On_Fault then
         --  The ROM expects to run from the crystal

         if Clock_Survives_Reset then
            Clock_Conf := Clock_Conf and not Clock_Conf_SOC_CLK_SEL;
            Asm ("memw", Volatile => True);
         end if;

         RTC_CNTL_OPTIONS0 :=
           RTC_CNTL_OPTIONS0 or RTC_CNTL_OPTIONS0_SW_SYS_RST;
         --  Resets all but the RTC and its memory
         Asm ("memw", Volatile => True);
      end if;

      --  A debug probe can still read the console

      loop
         Asm ("nop", Volatile => True);
      end loop;
   end Stop;

end System.Machine_Reset;
