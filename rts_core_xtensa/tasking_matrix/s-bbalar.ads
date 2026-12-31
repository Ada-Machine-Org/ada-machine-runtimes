--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm: the one timer behind Ada.Real_Time.Clock and "delay
--  until", with 64-bit times. The body belongs to the chip.
--  System.BB.Board_Support is the only user. All subprograms are called with
--  interrupts masked, except Read_Clock.

pragma Restrictions (No_Elaboration_Code);

with System.BB.Interrupts;
with System.BB.Time;

package System.BB.Alarm is
   pragma Preelaborate;

   function Interrupt return System.BB.Interrupts.Interrupt_ID
     with Inline;

   procedure Initialize;
   --  Starts the counter. The alarm stays off.

   procedure Enable;
   --  Lets the timer raise its interrupt. The interrupt controller is the job
   --  of the caller.

   function Read_Clock return System.BB.Time.Time;
   --  Never goes back

   procedure Set (Time : System.BB.Time.Time);
   --  Raises the interrupt at this time, or at once if it has passed. Replaces
   --  an earlier alarm.

   procedure Clear;
   --  Acknowledges the interrupt

end System.BB.Alarm;
