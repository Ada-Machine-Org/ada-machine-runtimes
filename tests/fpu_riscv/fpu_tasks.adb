with Ada.Real_Time;               use Ada.Real_Time;
with Ada.Real_Time.Timing_Events; use Ada.Real_Time.Timing_Events;
with System;

package body Fpu_Tasks is

   task Interrupter with Priority => System.Priority'Last;

   procedure Fpu_Scribble
     with Import, Convention => C, External_Name => "fpu_scribble";

   Event : Timing_Event;

   protected Scribbler
     with Interrupt_Priority => System.Interrupt_Priority'Last
   is
      procedure Start;
      procedure Handle (Event : in out Timing_Event);
   private
      Due : Time := Time_First;
   end Scribbler;

   protected body Scribbler is

      procedure Handle (Event : in out Timing_Event) is
      begin
         Fpu_Scribble;
         Events := Events + 1;
         Due := Due + Microseconds (700);
         Set_Handler (Event, Due, Handle'Access);
      end Handle;

      procedure Start is
      begin
         Due := Clock + Microseconds (700);
         Set_Handler (Event, Due, Handle'Access);
      end Start;

   end Scribbler;

   -----------------
   -- Interrupter --
   -----------------

   task body Interrupter is
      Next : Time := Clock;
   begin
      Scribbler.Start;
      loop
         Fpu_Set (16#4000_0000#, 1);
         Next := Next + Milliseconds (2);
         delay until Next;
         if Fpu_Changed (16#4000_0000#, 1) /= 0 then
            Wrong := Wrong + 1;
         end if;
         Rounds := Rounds + 1;
      end loop;
   end Interrupter;

end Fpu_Tasks;
