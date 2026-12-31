package body Rescue is

   Event : Ada.Real_Time.Timing_Events.Timing_Event;

   protected body Alarm is

      procedure Set (Due : Ada.Real_Time.Time) is
      begin
         Ada.Real_Time.Timing_Events.Set_Handler (Event, Due, Handler'Access);
      end Set;

      procedure Handler
        (Event : in out Ada.Real_Time.Timing_Events.Timing_Event)
      is null;

   end Alarm;

end Rescue;
