--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Times are compared as 64-bit integers here, so nothing of Ada.Real_Time is
--  used to say what the right result is.

with Ada.Execution_Time;            use Ada.Execution_Time;
with Ada.Execution_Time.Interrupts;
with Ada.Interrupts;
with Ada.Real_Time;                 use Ada.Real_Time;
with Ada.Synchronous_Task_Control;  use Ada.Synchronous_Task_Control;
with Ada.Task_Identification;       use Ada.Task_Identification;
with Ada.Unchecked_Conversion;
with Checks;                        use Checks;
with Interfaces;                    use Interfaces;
with Second_Task;
with System.Multiprocessors;

procedure Contracts_Tasking_Test is

   use type System.Multiprocessors.CPU_Range;

   Ticks : constant := 1.0 / Time_Unit;
   N     : constant Integer_64  := Integer_64 (Ticks);
   M     : constant Unsigned_64 := Unsigned_64 (Ticks);
   --  Steps of the clock in a second

   pragma Warnings (Off, "*may change between GNAT versions*");
   pragma Warnings (Off, "condition is always*");

   function Raw is new Ada.Unchecked_Conversion (Time, Unsigned_64);
   function Raw is new Ada.Unchecked_Conversion (Time_Span, Integer_64);
   function Raw is new Ada.Unchecked_Conversion (Duration, Integer_64);
   function Raw is new Ada.Unchecked_Conversion (CPU_Time, Unsigned_64);
   function Bits is new Ada.Unchecked_Conversion (Integer_64, Unsigned_64);
   function To_Time is new Ada.Unchecked_Conversion (Unsigned_64, Time);
   function To_CPU is new Ada.Unchecked_Conversion (Unsigned_64, CPU_Time);
   function To_Span is new Ada.Unchecked_Conversion (Integer_64, Time_Span);
   function To_Dur is new Ada.Unchecked_Conversion (Integer_64, Duration);

   function Is_Rounded (Result, Value, Divisor : Integer_64) return Boolean is
     (if Value >= 0
      then 2 * Value - Divisor < 2 * Divisor * Result
        and then 2 * Divisor * Result <= 2 * Value + Divisor
      else 2 * Value - Divisor <= 2 * Divisor * Result
        and then 2 * Divisor * Result < 2 * Value + Divisor);
   --  Whether Result is Value / Divisor to the nearest integer, and away from
   --  zero if halfway between two. The values are far from overflow.

   Seed : Unsigned_64 := 16#9E37_79B9_7F4A_7C15#;

   function Random return Unsigned_64;
   --  Of all magnitudes

   ------------
   -- Random --
   ------------

   function Random return Unsigned_64 is
   begin
      Seed := Seed xor Shift_Left (Seed, 13);
      Seed := Seed xor Shift_Right (Seed, 7);
      Seed := Seed xor Shift_Left (Seed, 17);
      return Shift_Right (Seed * 16#2545_F491_4F6C_DD1D#,
                          Natural (Seed mod 64));
   end Random;

   procedure Check_Conversions;
   procedure Check_Split (T : Unsigned_64; Good : in out Boolean);
   procedure Check_Operators
     (T, U : Unsigned_64; S : Integer_64; Good : in out Boolean);
   procedure Check_Times;
   procedure Check_Tasks;

   -----------------------
   -- Check_Conversions --
   -----------------------

   procedure Check_Conversions is
      Good : Boolean := True;

      procedure One (I : Integer);

      procedure One (I : Integer) is
         V : constant Integer_64 := Integer_64 (I);
      begin
         Good := Good
           and then Is_Rounded (Raw (Milliseconds (I)), V * N, 1_000)
           and then Is_Rounded (Raw (Microseconds (I)), V * N, 1_000_000)
           and then Raw (Seconds (I)) = V * N
           and then Raw (Minutes (I)) = V * N * 60;
      end One;

   begin
      One (-32_768);
      One (32_767);
      for I in -300 .. 300 loop
         One (I);
         One (I * 109);
      end loop;
      Check (Good, "units of time");

      Good := True;
      for I in 1 .. 300 loop
         declare
            V : constant Integer_64 :=
              Integer_64 (Random mod 4_000_000_000) - 2_000_000_000;
         begin
            Good := Good
              and then Is_Rounded
                (Raw (To_Duration (To_Span (V))), V * 1_000_000_000, N)
              and then Is_Rounded
                (Raw (To_Time_Span (To_Dur (V))), V * N, 1_000_000_000);
         end;
      end loop;
      Check (Good, "duration");
   end Check_Conversions;

   -----------------
   -- Check_Split --
   -----------------

   procedure Check_Split (T : Unsigned_64; Good : in out Boolean) is
      SC : Seconds_Count;
      TS : Time_Span;
   begin
      Split (To_Time (T), SC, TS);
      Good := Good
        and then Unsigned_64 (SC) = T / M
        and then Raw (TS) = Integer_64 (T mod M)
        and then Raw (Time'(Time_Of (SC, TS))) = T;

      Split (To_CPU (T), SC, TS);
      Good := Good
        and then Unsigned_64 (SC) = T / M
        and then Raw (TS) = Integer_64 (T mod M)
        and then Raw (CPU_Time'(Time_Of (SC, TS))) = T;
   end Check_Split;

   ---------------------
   -- Check_Operators --
   ---------------------

   procedure Check_Operators
     (T, U : Unsigned_64; S : Integer_64; Good : in out Boolean)
   is
      Size : constant Unsigned_64 := (if S < 0 then -Bits (S) else Bits (S));
      A    : constant CPU_Time := To_CPU (T);
      B    : constant CPU_Time := To_CPU (U);
   begin
      if (if S < 0 then T >= Size else T <= Unsigned_64'Last - Size) then
         Good := Good
           and then Raw (A + To_Span (S)) = T + Bits (S)
           and then Raw (To_Span (S) + A) = T + Bits (S)
           and then Raw (To_Time (T) + To_Span (S)) = T + Bits (S);
      end if;

      if (if S >= 0 then T >= Size else T <= Unsigned_64'Last - Size) then
         Good := Good
           and then Raw (A - To_Span (S)) = T - Bits (S)
           and then Raw (To_Time (T) - To_Span (S)) = T - Bits (S);
      end if;

      if (if T >= U then T - U < 2 ** 63 else U - T <= 2 ** 63) then
         Good := Good
           and then Bits (Raw (A - B)) = T - U
           and then Bits (Raw (Time_Span'(To_Time (T) - To_Time (U)))) = T - U;
      end if;

      Good := Good
        and then (A < B) = (T < U) and then (A <= B) = (T <= U)
        and then (A > B) = (T > U) and then (A >= B) = (T >= U)
        and then (A = B) = (T = U);
   end Check_Operators;

   -----------------
   -- Check_Times --
   -----------------

   procedure Check_Times is
      Edges : constant array (1 .. 9) of Unsigned_64 :=
        (0, 1, M - 1, M, 2 ** 63 - 1, 2 ** 63, 2 ** 63 + 1,
         2 ** 64 - 2, 2 ** 64 - 1);
      Good  : Boolean := True;
   begin
      for T of Edges loop
         Check_Split (T, Good);
         for U of Edges loop
            for S of Edges loop
               Check_Operators
                 (T, U,
                  (if S < 2 ** 63 then Integer_64 (S)
                   else -1 - Integer_64 (not S)),
                  Good);
            end loop;
         end loop;
      end loop;

      --  More whole seconds than a CPU_Time has, and a TS that makes up for it

      for D in 1 .. 300 loop
         Good := Good
           and then Raw (CPU_Time'(Time_Of
                      (Seconds_Count (Unsigned_64'Last / M) + 300,
                       Seconds (-300 - D)))) =
             (Unsigned_64'Last / M - Unsigned_64 (D)) * M;
      end loop;
      Check (Good, "limits");

      Good := True;
      for I in 1 .. 300 loop
         Check_Split (Random, Good);
         Check_Operators
           (Random, Random,
            (if I < 150 then Integer_64 (Random / 2)
             else -Integer_64 (Random / 2)),
            Good);
      end loop;
      Check (Good, "random times");

      Check (Raw (Time_First) = 0 and then Raw (Time_Last) = 2 ** 64 - 1
             and then Raw (Time_Span_First) = Integer_64'First
             and then Raw (Time_Span_Last) = Integer_64'Last
             and then Raw (Time_Span_Unit) = 1 and then Raw (Tick) = 1
             and then Raw (CPU_Time_First) = 0
             and then Raw (CPU_Time_Last) = 2 ** 64 - 1
             and then Raw (CPU_Tick) = 1,
             "constants");
      Check (Unsigned_64'Last / M > 9_000_000_000, "285 years are a Time");

      Good := True;
      for I in 1 .. 300 loop
         declare
            Before : constant Time := Clock;
            After  : constant Time := Clock;
         begin
            Good := Good
              and then After >= Before
              and then After <= Time_Of (9_000_000_000, Time_Span_Zero);
         end;
      end loop;
      Check (Good, "Clock");
   end Check_Times;

   -----------------
   -- Check_Tasks --
   -----------------

   procedure Check_Tasks is
      Good : Boolean := True;
      Me   : constant Task_Id := Current_Task;
   begin
      Check (Me /= Null_Task_Id and then Me = Me and then Me = Current_Task,
             "Current_Task");
      Check (Is_Callable (Me) and then not Is_Terminated (Me), "Is_Callable");
      Check (Image (Me)'First = 1 and then Image (Me)'Last = 0
             and then Image (Null_Task_Id)'First = 1
             and then Image (Null_Task_Id)'Last = 0,
             "Image");
      Check (Second_Task.In_Bounds (Me), "clock of this task");

      Set_True (Second_Task.Go);
      Suspend_Until_True (Second_Task.Ready);
      Check (Second_Task.Id /= Null_Task_Id and then Second_Task.Id /= Me
             and then Me /= Second_Task.Id, "another task");
      Check (Second_Task.Clock_In_Bounds
             and then Second_Task.In_Bounds (Second_Task.Id),
             "clock of another task");

      Check (Clock_For_Interrupts <= Time_Of (9_000_000_000),
             "clock of the interrupts");
      for I in Ada.Interrupts.Interrupt_ID loop
         Good := Good
           and then Ada.Execution_Time.Interrupts.Supported (I)
           and then Ada.Execution_Time.Interrupts.Clock (I) <=
             Time_Of (9_000_000_000);
      end loop;
      Check (Good, "clock of each interrupt");
      Check (System.Multiprocessors.Number_Of_CPUs = 1, "Number_Of_CPUs");
   end Check_Tasks;

begin
   Check_Conversions;
   Check_Times;
   Check_Tasks;
   Finish;
end Contracts_Tasking_Test;
