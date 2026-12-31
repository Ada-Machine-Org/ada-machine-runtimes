with Ada.Real_Time;       use Ada.Real_Time;
with Checks;              use Checks;
with Rescue;
with System.Machine_Code; use System.Machine_Code;

procedure Wake_Up_Test is

   Late : constant Time_Span := Milliseconds (500);
   --  Not less: Renode sees an interrupt that comes while the processor falls
   --  asleep only at the end of its time slice of 0.1 s

   procedure Wait (Phase : Natural) with No_Inline;
   --  Each value takes about one clock of the processor more than the one
   --  before

   procedure Wait (Phase : Natural) is
   begin
      for Turn in 1 .. Phase / 4 loop
         Asm ("nop", Volatile => True);
      end loop;

      --  A branch that is taken costs one clock more than one that is not

      if Phase mod 2 = 1 then
         Asm ("nop; nop", Volatile => True);
      end if;
      if Phase / 2 mod 2 = 1 then
         Asm ("nop; nop; nop", Volatile => True);
      end if;
   end Wait;

   Next, Now   : Time;
   Early, Lost : Natural := 0;
begin
   --  The length of the delay moves the alarm in steps of the kernel's timer,
   --  up to a microsecond, over the way into the idle task. Wait moves that way
   --  against the ticks of the timer.

   Search :
   for Length in 0 .. 79 loop
      for Phase in 0 .. 159 loop
         Rescue.Alarm.Set (Clock + 2 * Late);
         Wait (Phase);
         Next := Clock + Nanoseconds (250 * Length);
         delay until Next;
         Now := Clock;

         if Now < Next then
            Early := Early + 1;
         elsif Now - Next >= Late then
            Lost := Lost + 1;
         end if;

         exit Search when Lost = 3;     --  each takes a second
      end loop;
   end loop Search;

   Check (Lost = 0, "no wake-up gets lost");
   Check (Early = 0, "none is early");
   Finish;
end Wake_Up_Test;
