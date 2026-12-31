--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Machine_Reset for AVR

with Rts_Config;
with System.Machine_Code; use System.Machine_Code;

package body System.Machine_Reset is

   procedure Restart
     with Import, Convention => C, External_Name => "__gnat_restart",
          No_Return;
   --  startup.S

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      if Rts_Config.Restart_On_Fault then
         Restart;
      end if;

      --  A debugger can still read the console. No SLEEP: without interrupts
      --  only a reset would end it, and some debuggers lose the chip.

      Asm ("cli" & ASCII.LF & "1: rjmp 1b", Volatile => True);
      loop
         null;
      end loop;
   end Stop;

end System.Machine_Reset;
