with Ada.Real_Time; use Ada.Real_Time;
with Checks;
with Fpu_Tasks;     use Fpu_Tasks;
with System;

procedure Fpu_Test with Priority => System.Priority'First is
   Stop    : constant Time := Clock + Milliseconds (200);
   Changed : Natural := 0;
begin
   while Clock < Stop loop
      Changed := Changed + Fpu_Spin (16#1234_0000#, 2, 1_000_000);
   end loop;
   Checks.Check (Rounds > 10, "the other task interrupted this one");
   Checks.Check (Events > Rounds, "a handler interrupted both");
   Checks.Check (Changed = 0, "f0 .. f31 and frm after an interrupt");
   Checks.Check (Wrong = 0, "fs0 .. fs11 and frm after a delay");
   Checks.Finish;
end Fpu_Test;
