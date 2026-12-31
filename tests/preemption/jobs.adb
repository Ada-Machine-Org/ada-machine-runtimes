with Ada.Real_Time;                   use Ada.Real_Time;
with Ada.Synchronous_Task_Control;    use Ada.Synchronous_Task_Control;
with Software_Interrupts;
with System;
with Work;

package body Jobs is

   Start : array (1 .. 2) of Suspension_Object;

   task Fast with Priority => System.Priority'Last - 1;
   task Slow with Priority => System.Priority'Last - 2;

   procedure Go is
   begin
      Set_True (Start (1));
      Set_True (Start (2));
   end Go;

   task body Fast is
      Next : Time;
      N    : Natural := 0;
   begin
      Suspend_Until_True (Start (1));
      Next := Clock;

      loop
         Next := Next + Microseconds (1_300);
         delay until Next;
         N := N + 1;

         if not Work.Recursion (N mod 12, N) then
            Errors := Errors + 1;
         end if;

         Software_Interrupts.Set
           (if N mod 3 = 0 then Software_Interrupts.Second
            else Software_Interrupts.First);
      end loop;
   end Fast;

   task body Slow is
      Next : Time;
      N    : Natural := 0;
   begin
      Suspend_Until_True (Start (2));
      Next := Clock;

      loop
         Next := Next + Microseconds (1_700);
         delay until Next;
         N := N + 1;

         if not Work.Recursion (15, -N) then
            Errors := Errors + 1;
         end if;

         Rounds := N;
      end loop;
   end Slow;

end Jobs;
