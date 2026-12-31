with Ada.Real_Time.Timing_Events;
with System;

--  One more alarm, behind the one that a task waits for. It does nothing, but
--  its interrupt makes the kernel look for the task to run. So a task that
--  missed its wake-up goes on late, not never.

package Rescue is

   protected Alarm with Interrupt_Priority => System.Interrupt_Priority'Last is

      procedure Set (Due : Ada.Real_Time.Time);
      --  In place of the one before

      procedure Handler
        (Event : in out Ada.Real_Time.Timing_Events.Timing_Event);

   end Alarm;

end Rescue;
