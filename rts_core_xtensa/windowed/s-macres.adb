--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for ESP32 and ESP32-S3

with Interfaces;                 use Interfaces;
with Rts_Config;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Machine_Code;        use System.Machine_Code;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.Machine_Reset is

   Options_0 : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC_CNTL_OPTIONS0);

   Clock_Conf : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC_CNTL_CLK_CONF);

   Software_System_Reset : constant := 2 ** 31;
   --  RTC_CNTL_SW_SYS_RST: resets all but the RTC and its memory

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      Asm ("rsil a8, 15", Clobber => "a8", Volatile => True);

      if Rts_Config.Restart_On_Fault then
         --  The ROM expects to run from the crystal

         if Clock_Survives_Reset then
            Clock_Conf := Clock_Conf and not (3 * 2 ** 27);
            Asm ("memw", Volatile => True);
         end if;

         Options_0 := Options_0 or Software_System_Reset;
         Asm ("memw", Volatile => True);
      end if;

      --  A debug probe can still read the console

      loop
         Asm ("nop", Volatile => True);
      end loop;
   end Stop;

end System.Machine_Reset;
