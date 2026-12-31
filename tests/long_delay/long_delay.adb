with Ada.Real_Time; use Ada.Real_Time;
with Checks;

procedure Long_Delay is
   Start : constant Time := Clock;
   Good  : Boolean := True;
   Next  : Time := Start;
   Now   : Time;
begin
   --  Twice around the counter in one delay, then in steps of ten minutes

   Next := Start + Seconds (9_000);
   delay until Next;
   Now := Clock;
   Checks.Check (Now >= Next and then Now - Next < Milliseconds (10),
                 "delay of 9000 s");

   for J in 1 .. 10 loop
      Next := Next + Seconds (600);
      delay until Next;
      Now := Clock;
      Good := Good and then Now >= Next
        and then Now - Next < Milliseconds (10);
   end loop;

   Checks.Check (Good, "ten delays of 600 s");

   --  Around the time that programming the alarm and the change to the idle
   --  task take, in steps of one or a few instructions. One that is missed comes
   --  minutes late. The alarm must also not get lost between two instructions
   --  of the context switch. Up to 0.1 s is the simulator: Renode sees an
   --  interrupt that comes while the processor falls asleep only at the end of
   --  its time slice.

   Good := True;
   for J in 1 .. 6_000 loop
      Next := Clock + Nanoseconds
        ((if J mod 2 = 0 then J / 2 mod 60 * 500 else J / 2 mod 100 * 40));
      delay until Next;
      Now := Clock;
      Good := Good and then Now >= Next
        and then Now - Next < Seconds (1);
   end loop;

   Checks.Check (Good, "6000 delays of 0 .. 30 us");
   Checks.Finish;
end Long_Delay;
