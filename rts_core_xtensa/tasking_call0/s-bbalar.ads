--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm: the one timer behind Ada.Real_Time.Clock and "delay
--  until". System.BB.Board_Support is the only user. All subprograms are
--  called with interrupts masked, except Read_Clock.

pragma Restrictions (No_Elaboration_Code);

with System.BB.Board_Support;
with System.BB.Interrupts;

package System.BB.Alarm is
   pragma Preelaborate;

   subtype Timer_Interval is System.BB.Board_Support.Time.Timer_Interval;

   function Interrupt return System.BB.Interrupts.Interrupt_ID
     with Inline;

   function Read_Clock return Timer_Interval
     with Inline;
   --  A counter that uses all 32 bits and wraps around

   procedure Set (Ticks : Timer_Interval);
   --  Raises the interrupt Ticks from now, or at once if that moment passes
   --  while the timer is being programmed. Replaces an earlier alarm.

   procedure Clear;
   --  Acknowledges the interrupt

end System.BB.Alarm;
