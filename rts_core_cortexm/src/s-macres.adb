--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for Cortex-M

with Interfaces;          use Interfaces;
with Rts_Config;
with System.Machine_Code; use System.Machine_Code;
with System.Machine_Reset.Registers;

package body System.Machine_Reset is

   use Registers;

   System_Reset_Request : constant Unsigned_32 :=
     SCB_AIRCR_VECTKEY_KEY or SCB_AIRCR_SYSRESETREQ;

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      Asm ("cpsid i", Volatile => True);

      if Rts_Config.Restart_On_Fault then
         Asm ("dsb", Volatile => True);
         SCB_AIRCR := System_Reset_Request;
         Asm ("dsb", Volatile => True);
      end if;

      --  A debug probe can still read the console

      loop
         Asm ("wfi", Volatile => True);
      end loop;
   end Stop;

end System.Machine_Reset;
