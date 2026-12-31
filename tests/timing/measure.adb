with Ada.Real_Time;                use Ada.Real_Time;
with Ada.Synchronous_Task_Control; use Ada.Synchronous_Task_Control;
with Ada.Text_IO;
with Interfaces;    use Interfaces;
with Checks;
with System;

package body Measure is

   Rounds : constant := 500;

   Go : Suspension_Object;

   Turns : Natural := 0 with Volatile;

   task Partner with Priority => System.Priority'First + 2,
                     Storage_Size => 1024;

   protected Counter with Priority => System.Priority'Last is
      procedure Add;
      function Value return Natural;
   private
      Number : Natural := 0;
   end Counter;

   protected body Counter is
      procedure Add is
      begin
         Number := Number + 1;
      end Add;

      function Value return Natural is (Number);
   end Counter;

   task body Partner is
   begin
      loop
         Suspend_Until_True (Go);
         Turns := Turns + 1;
      end loop;
   end Partner;

   procedure Show (Name : String; Span : Time_Span; Count : Positive);

   ----------
   -- Show --
   ----------

   procedure Show (Name : String; Span : Time_Span; Count : Positive) is
      Total : constant Long_Long_Integer :=
        Long_Long_Integer (To_Duration (Span) * 1_000_000) * 1_000;
      --  Not Span / Nanoseconds (1): that can be less than the clock resolves
   begin
      Ada.Text_IO.Put (Name);
      Ada.Text_IO.Put (Integer_32'Image (Integer_32 (Total / Long_Long_Integer (Count))));
      Ada.Text_IO.Put_Line (" ns");
   end Show;

   ---------
   -- Run --
   ---------

   procedure Run is
      Start    : Time;
      Baseline : Time_Span;
   begin
      delay until Clock + Milliseconds (5);

      Start := Clock;
      for J in 1 .. Rounds loop
         Turns := Turns;
      end loop;
      Baseline := Clock - Start;

      --  Set_True lets the partner run at once, and it comes back when it
      --  waits again: two switches

      Turns := 0;
      Start := Clock;
      for J in 1 .. Rounds loop
         Set_True (Go);
      end loop;
      Show ("task switch   ", Clock - Start - Baseline, 2 * Rounds);
      Checks.Check (Turns = Rounds, "every switch happened");

      Start := Clock;
      for J in 1 .. Rounds loop
         Counter.Add;
      end loop;
      Show ("protected call", Clock - Start - Baseline, Rounds);
      Checks.Check (Counter.Value = Rounds, "every call happened");
      Checks.Finish;
   end Run;

end Measure;
