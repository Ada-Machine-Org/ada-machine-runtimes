--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Interrupt_Lock for Cortex-M: PRIMASK

with System.Machine_Code; use System.Machine_Code;

package body System.Interrupt_Lock
  with SPARK_Mode => Off
is
   procedure Acquire (Before : out Previous) is
   begin
      Asm ("mrs %0, PRIMASK" & ASCII.LF & ASCII.HT & "cpsid i",
           Outputs  => Previous'Asm_Output ("=r", Before),
           Clobber  => "memory",
           Volatile => True);
   end Acquire;

   procedure Release (Before : Previous) is
   begin
      Asm ("msr PRIMASK, %0",
           Inputs   => Previous'Asm_Input ("r", Before),
           Clobber  => "memory",
           Volatile => True);
   end Release;
end System.Interrupt_Lock;
