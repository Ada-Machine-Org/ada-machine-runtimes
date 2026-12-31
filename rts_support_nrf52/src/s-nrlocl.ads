--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.NRF52_Low_Clock: the 32.768 kHz clock (LFCLK) of an nRF52. The
--  tasking runtimes start it for their timer; in the light runtime it is up to
--  the application.

pragma Restrictions (No_Elaboration_Code);

package System.NRF52_Low_Clock
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => (Hardware, Current)
is
   pragma Preelaborate;

   type Source is
     (Stopped,
      RC,             --  internal, up to 5 % wrong unless calibrated
      Crystal,        --  32.768 kHz crystal
      Synthesized);   --  from the 32 MHz crystal, which then always runs
   for Source use (0, 1, 2, 3);
   for Source'Size use 32;

   Current : Source := Stopped
     with Volatile, Async_Readers, Export,
          External_Name => "__low_clock_source";
   --  What the clock runs from; also for a debug probe

   procedure Start (Wanted : Source)
     with Pre => Wanted /= Stopped, Always_Terminates,
          Global => (In_Out => Hardware, Output => Current),
          Post => Current in Stopped | RC | Wanted
                    or else (Wanted = Crystal and then Current = Synthesized);
   --  Restarts the clock from this source. A crystal takes up to half a
   --  second. If it does not start, the clock is synthesized, and if that
   --  fails too, it comes from the internal oscillator. Stopped afterwards:
   --  none of them has started. Uses SysTick for the time limits and leaves it
   --  switched off.

end System.NRF52_Low_Clock;
