with Ada.Real_Time.Timing_Events;
with System;

package Unhandled_Task is

   Lost : exception;

   task Loser with Priority => System.Default_Priority + 1;

   Event : Ada.Real_Time.Timing_Events.Timing_Event;

   protected Object with Interrupt_Priority => System.Interrupt_Priority'Last is
      procedure Handler
        (Event : in out Ada.Real_Time.Timing_Events.Timing_Event);
   end Object;

end Unhandled_Task;
