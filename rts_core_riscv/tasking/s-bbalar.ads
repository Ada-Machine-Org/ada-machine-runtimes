--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm: the one timer behind Ada.Real_Time.Clock and "delay
--  until". Each body uses another timer; System.BB.Board_Support is the only
--  user. This is the version for the kernel variant timer64: the clock counts
--  up in 64 bits and never wraps, and an alarm is an absolute time.
--  All subprograms are called with interrupts masked, except Read_Clock.

pragma Restrictions (No_Elaboration_Code);

with System.BB.Interrupts;
with System.BB.Time;

package System.BB.Alarm is
   pragma Preelaborate;

   function Interrupt return System.BB.Interrupts.Interrupt_ID
     with Inline;
   --  The interrupt of the timer

   procedure Initialize;
   --  Makes sure that the clock runs. The alarm is off afterwards.

   procedure Enable;
   --  Lets the timer raise its interrupt. Called once, when the kernel has
   --  installed its handler and prepared the interrupt controller.

   function Read_Clock return System.BB.Time.Time;
   --  In units of 1 / Ticks_Per_Second

   procedure Set (Ticks : System.BB.Time.Time);
   --  Raises the interrupt when the clock reaches Ticks, or at once if that
   --  time has passed. Replaces an earlier alarm.

   procedure Clear;
   --  Takes the interrupt back and turns the alarm off

end System.BB.Alarm;
