--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Interrupt_Lock for AVR: the bit I of the status register

with Interfaces;          use Interfaces;
with System.Machine_Code; use System.Machine_Code;

package body System.Interrupt_Lock
  with SPARK_Mode => Off
is
   -------------
   -- Acquire --
   -------------

   procedure Acquire (Before : out Previous) is
      Status : Unsigned_8;
   begin
      Asm ("in %0, 0x3f" & ASCII.LF & ASCII.HT & "cli",
           Outputs  => Unsigned_8'Asm_Output ("=r", Status),
           Clobber  => "memory",
           Volatile => True);
      Before := Previous (Status);
   end Acquire;

   -------------
   -- Release --
   -------------

   procedure Release (Before : Previous) is
   begin
      Asm ("out 0x3f, %0",
           Inputs   => Unsigned_8'Asm_Input ("r", Unsigned_8 (Before)),
           Clobber  => "memory",
           Volatile => True);
   end Release;

end System.Interrupt_Lock;
