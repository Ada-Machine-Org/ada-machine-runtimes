--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for RISC-V

with Rts_Config;
with System.Chip_Reset;
with System.Machine_Code; use System.Machine_Code;

package body System.Machine_Reset is

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      Asm ("csrci mstatus, 8", Volatile => True);

      if Rts_Config.Restart_On_Fault then
         System.Chip_Reset.Request;
      end if;

      --  A debug probe can still read the console

      loop
         Asm ("wfi", Volatile => True);
      end loop;
   end Stop;

end System.Machine_Reset;
