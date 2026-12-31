with Ada.Real_Time;         use Ada.Real_Time;
with Ada.Text_IO;
with Checks;
with Workers;
with System;

--  The main program checks what it can alone, and then ends. The rest of the
--  test goes on in the tasks of Workers, so it also shows that a program lives
--  on after its main subprogram has returned.

procedure Tasking_Test with Priority => System.Priority'First + 2 is
   Start, Stop : Time;
   Last, Now   : Time;
   Forward     : Boolean := True;
begin
   Ada.Text_IO.Put_Line ("hello from the environment task");

   Start := Clock;
   delay until Start + Milliseconds (20);
   Stop := Clock;
   Checks.Check (Stop - Start >= Milliseconds (20), "delay is long enough");
   Checks.Check (Stop - Start < Milliseconds (40), "delay is not too long");

   Last := Clock;
   for J in 1 .. 20_000 loop
      Now := Clock;
      Forward := Forward and then Now >= Last;
      Last := Now;
   end loop;
   Checks.Check (Forward, "Clock never goes back");

   delay until Clock - Milliseconds (5);
   Checks.Check (True, "delay until a time in the past");

   Workers.Go;
end Tasking_Test;
