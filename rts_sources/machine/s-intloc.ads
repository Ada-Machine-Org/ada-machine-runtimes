--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Interrupt_Lock: masks the interrupts of this core for a few
--  instructions and puts back what was there before. It is what every profile
--  has, also those without tasks. Each architecture has its own body.

package System.Interrupt_Lock
  with SPARK_Mode, Preelaborate, No_Elaboration_Code_All
is
   type Previous is private;

   procedure Acquire (Before : out Previous)
     with Inline_Always, Global => null, Always_Terminates;
   --  Masks interrupts. May be nested.

   procedure Release (Before : Previous)
     with Inline_Always, Global => null, Always_Terminates;
   --  Puts back the state found by the matching Acquire.

private
   type Previous is mod 2 ** Integer'Size;
end System.Interrupt_Lock;
