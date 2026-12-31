--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm: the 16-bit timer behind Ada.Real_Time.Clock and "delay
--  until": TCA0 of a tinyAVR or megaAVR-0, timer 1, 3, 4 or 5 of the others.
--  System.BB.Board_Support is the only user. All subprograms are called with
--  interrupts disabled.

pragma Restrictions (No_Elaboration_Code);

with System.BB.Board_Support;
with System.BB.Interrupts;

package System.BB.Alarm is
   pragma Preelaborate;

   subtype Timer_Interval is System.BB.Board_Support.Time.Timer_Interval;

   function Interrupt return System.BB.Interrupts.Interrupt_ID
     with Inline;
   --  The vector of the timer's first compare register

   procedure Initialize;
   --  Sets the clock of a chip that can do so, and starts the counter. The
   --  alarm stays off.

   procedure Enable;
   --  Lets the timer raise its interrupt. Called once, when the kernel has
   --  installed its handler.

   function Read_Clock return Timer_Interval;
   --  A counter that uses all 16 bits and wraps around

   procedure Set (Ticks : Timer_Interval);
   --  Raises the interrupt Ticks from now, or a few steps later if that moment
   --  passes while the timer is being programmed. Replaces an earlier alarm.
   --  Ticks has to be at most 7/8 of the period of the counter.

   procedure Clear;
   --  Acknowledges the interrupt

end System.BB.Alarm;
