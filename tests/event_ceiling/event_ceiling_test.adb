with Ada.Real_Time; use Ada.Real_Time;
with Alarms;
with Checks;        use Checks;

procedure Event_Ceiling_Test is
begin
   for Round in 1 .. 5 loop
      Alarms.Object.Work_Past (Clock + Milliseconds (5));
      delay until Clock + Milliseconds (5);
      if Alarms.Object.Calls /= Round then
         Check (False, "one call for each event");
      end if;
   end loop;

   Check (Alarms.Object.Calls = 5, "every event has come");
   Check (not Alarms.Object.Disturbed, "none during the protected action");
   Finish;
end Event_Ceiling_Test;
