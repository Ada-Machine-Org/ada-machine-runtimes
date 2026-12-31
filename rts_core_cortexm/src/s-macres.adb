--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for Cortex-M

with Interfaces;              use Interfaces;
with Rts_Config;
with System.Machine_Code;     use System.Machine_Code;
with System.Storage_Elements; use System.Storage_Elements;

package body System.Machine_Reset is

   AIRCR : Unsigned_32
     with Volatile, Import, Address => To_Address (16#E000_ED0C#);
   --  Application Interrupt and Reset Control Register

   System_Reset_Request : constant := 16#05FA_0004#;

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      Asm ("cpsid i", Volatile => True);

      if Rts_Config.Restart_On_Fault then
         Asm ("dsb", Volatile => True);
         AIRCR := System_Reset_Request;
         Asm ("dsb", Volatile => True);
      end if;

      --  A debug probe can still read the console

      loop
         Asm ("wfi", Volatile => True);
      end loop;
   end Stop;

end System.Machine_Reset;
