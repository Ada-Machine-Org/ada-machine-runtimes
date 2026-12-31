--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Interrupt_Lock for Xtensa: the field INTLEVEL of PS

with System.Machine_Code;  use System.Machine_Code;
with System.Xtensa_Levels;

package body System.Interrupt_Lock
  with SPARK_Mode => Off
is
   procedure Acquire (Before : out Previous) is
   begin
      --  Reads PS and sets the level in one instruction

      Asm ("rsil %0, %1",
           Outputs  => Previous'Asm_Output ("=r", Before),
           Inputs   =>
             Integer'Asm_Input ("i", System.Xtensa_Levels.Highest_Level),
           Clobber  => "memory",
           Volatile => True);
   end Acquire;

   procedure Release (Before : Previous) is
   begin
      Asm ("wsr %0, ps" & ASCII.LF & ASCII.HT & "rsync",
           Inputs   => Previous'Asm_Input ("r", Before),
           Clobber  => "memory",
           Volatile => True);
   end Release;
end System.Interrupt_Lock;
