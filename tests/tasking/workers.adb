with Ada.Real_Time;                 use Ada.Real_Time;
with Ada.Synchronous_Task_Control;  use Ada.Synchronous_Task_Control;
with Checks;
with Interfaces;                    use Interfaces;
with System;                        use System;
with Test_Interrupt;

package body Workers is

   Low    : constant Priority := Priority'First + 1;
   Middle : constant Priority := Low + 2;
   High   : constant Priority := Low + 3;

   Begin_Fast, Begin_Judge : Suspension_Object;

   function Line (Length : Natural) return String with No_Inline;
   --  Its result is on the secondary stack of the task

   function Line (Length : Natural) return String is ((1 .. Length => '-'));

   ----------------
   -- Shared data --
   ----------------

   protected Mailbox with Priority => High is
      procedure Put (Value : Integer);
      entry Get (Value : out Integer);
   private
      Full  : Boolean := False;
      Store : Integer := 0;
   end Mailbox;

   protected body Mailbox is
      procedure Put (Value : Integer) is
      begin
         Store := Value;
         Full  := True;
      end Put;

      entry Get (Value : out Integer) when Full is
      begin
         Value := Store;
         Full  := False;
      end Get;
   end Mailbox;

   protected Trace with Priority => High is
      procedure Fast_Ran;
      procedure Slow_Ran;
      function Fast return Natural;
      function Slow return Unsigned_32;
   private
      Fast_Count : Natural := 0;
      Slow_Count : Unsigned_32 := 0;       --  more than 2 ** 15 in a simulator
   end Trace;

   protected body Trace is
      procedure Fast_Ran is
      begin
         Fast_Count := Fast_Count + 1;
      end Fast_Ran;
      procedure Slow_Ran is
      begin
         Slow_Count := Slow_Count + 1;
      end Slow_Ran;
      function Fast return Natural is (Fast_Count);
      function Slow return Unsigned_32 is (Slow_Count);
   end Trace;

   Rounds : constant := 50;

   task Fast with Priority => High;
   task Slow with Priority => Low;
   task Judge with Priority => Middle;

   --  Fast wakes up every 2 ms and has to interrupt Slow, which only computes

   task body Fast is
      Next : Time;
   begin
      Suspend_Until_True (Begin_Fast);
      Next := Clock;
      for J in 1 .. Rounds loop
         Next := Next + Milliseconds (2);
         delay until Next;
         Trace.Fast_Ran;
         Mailbox.Put (J);
      end loop;
      Set_True (Begin_Judge);
      loop
         Next := Next + Seconds (3600);
         delay until Next;
      end loop;
   end Fast;

   Sum : Long_Long_Integer := 0 with Volatile;
   X   : Float := 1.0 with Volatile;

   task body Slow is
   begin
      loop
         --  Floating point in two tasks: the registers must survive a switch
         X := X * 1.000_1;
         if X > 2.0 then
            X := 1.0;
         end if;
         Sum := Sum + 1;
         Trace.Slow_Ran;
      end loop;
   end Slow;

   task body Judge is
      Value : Integer;
      Start : Time;
      F     : Float := 3.0;
   begin
      Suspend_Until_True (Begin_Judge);
      Checks.Check (Trace.Fast = Rounds, "periodic task ran every time");
      Mailbox.Get (Value);
      Checks.Check (Value = Rounds, "entry of a protected object");
      Checks.Check (Line (Value / 8) & '>' = Line (Rounds / 8) & '>',
                    "secondary stack of a task");

      Start := Clock;
      declare
         Before : constant Unsigned_32 := Trace.Slow;
      begin
         for J in 1 .. 20 loop
            F := F * 1.5;
            delay until Clock + Milliseconds (1);
            F := F / 1.5;
         end loop;
         Checks.Check (Trace.Slow > Before, "low task runs in between");
      end;
      Checks.Check (abs (F - 3.0) < 0.001, "Float over a task switch");
      Checks.Check (X in 1.0 .. 2.001, "Float of the other task");
      Checks.Check (Clock - Start >= Milliseconds (20), "20 delays");

      if Test_Interrupt.Available then
         for J in 1 .. 3 loop
            Test_Interrupt.Trigger;
            Test_Interrupt.Handler.Wait;
         end loop;
         Checks.Check (Test_Interrupt.Handler.Count = 3, "interrupts");
      end if;

      Checks.Finish;
      delay until Time_Last;
   end Judge;

   procedure Go is
   begin
      Set_True (Begin_Fast);
   end Go;

end Workers;
