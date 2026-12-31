with Ada.Real_Time.Timing_Events;
with System;

package Alarms is

   Event : Ada.Real_Time.Timing_Events.Timing_Event;

   protected Object with Interrupt_Priority => System.Interrupt_Priority'Last is

      procedure Work_Past (Due : Ada.Real_Time.Time);
      --  Sets the event for Due and stays here for some time longer

      procedure Handler
        (Event : in out Ada.Real_Time.Timing_Events.Timing_Event);

      function Calls return Natural;
      function Disturbed return Boolean;

   private
      Count   : Natural := 0;
      Working : Boolean := False with Volatile;
      Failed  : Boolean := False;
   end Object;

end Alarms;
