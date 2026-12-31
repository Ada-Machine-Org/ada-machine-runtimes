with Ada.Real_Time; use Ada.Real_Time;

package body Alarms is

   protected body Object is

      procedure Work_Past (Due : Ada.Real_Time.Time) is
      begin
         Working := True;
         Ada.Real_Time.Timing_Events.Set_Handler
           (Event, Due, Handler'Access);
         while Clock < Due + Milliseconds (5) loop
            null;
         end loop;
         Working := False;
      end Work_Past;

      procedure Handler
        (Event : in out Ada.Real_Time.Timing_Events.Timing_Event)
      is
         pragma Unreferenced (Event);
      begin
         Count  := Count + 1;
         Failed := Failed or else Working;
      end Handler;

      function Calls return Natural is (Count);
      function Disturbed return Boolean is (Failed);

   end Object;

end Alarms;
