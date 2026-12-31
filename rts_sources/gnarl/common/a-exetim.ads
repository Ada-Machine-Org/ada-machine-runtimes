------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--                   A D A . E X E C U T I O N _ T I M E                    --
--                                                                          --
--                                 S p e c                                  --
--                                                                          --
-- This specification is derived from the Ada Reference Manual for use with --
-- GNAT.  In accordance with the copyright of that document, you can freely --
-- copy and modify this specification,  provided that if you redistribute a --
-- modified version,  any changes that you have made are clearly indicated. --
--                                                                          --
------------------------------------------------------------------------------

--  ARM D.14 defines ``Ada.Execution_Time`` as a means to measure the execution
--  time of tasks and interrupts . Execution time is measured in ``CPU_Time``.

--  Changed from the original: the contracts, Always_Terminates and the ghost
--  entities As_Real_Time and CPU_Time_Last_Second have been added.

--  Preconditions, postconditions and ghost code in this unit are meant for
--  analysis only, not for run-time checking. The exceptions of ARM D.14 are
--  still raised: Program_Error by Clock for Null_Task_Id, Constraint_Error if
--  a result is out of range.

pragma Assertion_Policy (Pre            => Ignore,
                         Post           => Ignore,
                         Contract_Cases => Ignore,
                         Ghost          => Ignore);

with Ada.Task_Identification;
with Ada.Real_Time;

with System.OS_Interface;

package Ada.Execution_Time with
  SPARK_Mode,
  Always_Terminates
is

   type CPU_Time is private;

   CPU_Time_First : constant CPU_Time;
   CPU_Time_Last  : constant CPU_Time;
   CPU_Time_Unit  : constant := Ada.Real_Time.Time_Unit;
   CPU_Tick       : constant Ada.Real_Time.Time_Span;

   use type Ada.Task_Identification.Task_Id;
   use type Ada.Real_Time.Seconds_Count;
   use type Ada.Real_Time.Time;
   use type Ada.Real_Time.Time_Span;

   function As_Real_Time (T : CPU_Time) return Ada.Real_Time.Time with
     Ghost,
     Global => null,
     Post   =>
       As_Real_Time'Result >=
         Ada.Real_Time.Time_Of (0, Ada.Real_Time.Time_Span_Zero);
   --  The time of the clock that has as many ticks as T. The postconditions
   --  of this package say with it what the operations of CPU_Time do. There
   --  is no CPU_Time before 0.

   CPU_Time_Last_Second : constant Ada.Real_Time.Seconds_Count :=
     (2 ** 64 - 1) / System.OS_Interface.Ticks_Per_Second
   with Ghost;
   --  The whole seconds of CPU_Time_Last, which has 2 ** 64 - 1 ticks

   function Clock
     (T : Ada.Task_Identification.Task_Id :=
        Ada.Task_Identification.Current_Task)
      return CPU_Time
   with
     Volatile_Function,
     Global => Ada.Real_Time.Clock_Time,
     Pre    => T /= Ada.Task_Identification.Null_Task_Id,
     Post   =>
       As_Real_Time (Clock'Result) >=
         Ada.Real_Time.Time_Of (0, Ada.Real_Time.Time_Span_Zero)
       and then As_Real_Time (Clock'Result) <=
         Ada.Real_Time.Time_Of (9_000_000_000, Ada.Real_Time.Time_Span_Zero);
   --  A task has not run for longer than the program, see Ada.Real_Time.Clock

   --  The preconditions of the next four say that the result is in the range
   --  of its type.

   function "+"
     (Left  : CPU_Time;
      Right : Ada.Real_Time.Time_Span) return CPU_Time
   with
     Global => null,
     Pre    =>
       (if Right >= Ada.Real_Time.Time_Span_Zero then
          As_Real_Time (Left) <= Ada.Real_Time.Time_Last - Right
        else
          As_Real_Time (Left) >= Ada.Real_Time.Time_First - Right),
     Post   => As_Real_Time ("+"'Result) = As_Real_Time (Left) + Right;

   function "+"
     (Left  : Ada.Real_Time.Time_Span;
      Right : CPU_Time) return CPU_Time
   with
     Global => null,
     Pre    =>
       (if Left >= Ada.Real_Time.Time_Span_Zero then
          As_Real_Time (Right) <= Ada.Real_Time.Time_Last - Left
        else
          As_Real_Time (Right) >= Ada.Real_Time.Time_First - Left),
     Post   => As_Real_Time ("+"'Result) = As_Real_Time (Right) + Left;

   function "-"
     (Left  : CPU_Time;
      Right : Ada.Real_Time.Time_Span) return CPU_Time
   with
     Global => null,
     Pre    =>
       (if Right >= Ada.Real_Time.Time_Span_Zero then
          As_Real_Time (Left) >= Ada.Real_Time.Time_First + Right
        else
          As_Real_Time (Left) <= Ada.Real_Time.Time_Last + Right),
     Post   => As_Real_Time ("-"'Result) = As_Real_Time (Left) - Right;

   function "-"
     (Left  : CPU_Time;
      Right : CPU_Time) return Ada.Real_Time.Time_Span
   with
     Global => null,
     Pre    =>
       (if As_Real_Time (Left) >= As_Real_Time (Right) then
          As_Real_Time (Left) <= Ada.Real_Time.Time_First
                                   + Ada.Real_Time.Time_Span_Last
          or else As_Real_Time (Left) - Ada.Real_Time.Time_Span_Last
                    <= As_Real_Time (Right)
        else
          As_Real_Time (Right) < Ada.Real_Time.Time_First
                                   - Ada.Real_Time.Time_Span_First
          or else As_Real_Time (Right) + Ada.Real_Time.Time_Span_First
                    <= As_Real_Time (Left)),
     Post   => "-"'Result = As_Real_Time (Left) - As_Real_Time (Right);

   --  Contract_Cases for the next four, and no Post: with a Post the compiler
   --  makes functions of these intrinsic operations.

   function "<"  (Left, Right : CPU_Time) return Boolean with
     Global => null,
     Contract_Cases =>
       (As_Real_Time (Left) < As_Real_Time (Right) => "<"'Result,
        others => not "<"'Result);
   function "<=" (Left, Right : CPU_Time) return Boolean with
     Global => null,
     Contract_Cases =>
       (As_Real_Time (Left) <= As_Real_Time (Right) => "<="'Result,
        others => not "<="'Result);
   function ">"  (Left, Right : CPU_Time) return Boolean with
     Global => null,
     Contract_Cases =>
       (As_Real_Time (Left) > As_Real_Time (Right) => ">"'Result,
        others => not ">"'Result);
   function ">=" (Left, Right : CPU_Time) return Boolean with
     Global => null,
     Contract_Cases =>
       (As_Real_Time (Left) >= As_Real_Time (Right) => ">="'Result,
        others => not ">="'Result);

   procedure Split
     (T  : CPU_Time;
      SC : out Ada.Real_Time.Seconds_Count;
      TS : out Ada.Real_Time.Time_Span)
   with
     Global => null,
     Post   =>
       SC <= CPU_Time_Last_Second
         and then TS >= Ada.Real_Time.Time_Span_Zero
         and then TS < Ada.Real_Time.Seconds (1)
         and then As_Real_Time (T) = Ada.Real_Time.Time_Of (SC, TS);

   function Time_Of
     (SC : Ada.Real_Time.Seconds_Count;
      TS : Ada.Real_Time.Time_Span := Ada.Real_Time.Time_Span_Zero)
      return CPU_Time
   with
     Global => null,
     Pre    =>
       (if SC <= CPU_Time_Last_Second then
          (if TS >= Ada.Real_Time.Time_Span_Zero then
             Ada.Real_Time.Time_Of (SC, Ada.Real_Time.Time_Span_Zero) <=
               Ada.Real_Time.Time_Last - TS
           else
             Ada.Real_Time.Time_Of (SC, Ada.Real_Time.Time_Span_Zero) >=
               Ada.Real_Time.Time_First - TS)
        else
          TS < Ada.Real_Time.Time_Span_Zero
            and then SC - CPU_Time_Last_Second <= CPU_Time_Last_Second
            and then
              Ada.Real_Time.Time_Of
                (SC - CPU_Time_Last_Second, Ada.Real_Time.Time_Span_Zero) <=
              (Ada.Real_Time.Time_First - TS)
                + (Ada.Real_Time.Time_Last
                   - Ada.Real_Time.Time_Of
                       (CPU_Time_Last_Second, Ada.Real_Time.Time_Span_Zero))),
     Post   =>
       As_Real_Time (Time_Of'Result) = Ada.Real_Time.Time_Of (SC, TS);
   --  The precondition says that the result is in the range of CPU_Time. More
   --  than CPU_Time_Last_Second seconds need a TS that brings the sum back
   --  into it.

   Interrupt_Clocks_Supported          : constant Boolean := True;
   Separate_Interrupt_Clocks_Supported : constant Boolean := True;

   function Clock_For_Interrupts return CPU_Time with
     Volatile_Function,
     Global => Ada.Real_Time.Clock_Time,
     Pre    => Interrupt_Clocks_Supported,
     Post   =>
       As_Real_Time (Clock_For_Interrupts'Result) >=
         Ada.Real_Time.Time_Of (0, Ada.Real_Time.Time_Span_Zero)
       and then As_Real_Time (Clock_For_Interrupts'Result) <=
         Ada.Real_Time.Time_Of (9_000_000_000, Ada.Real_Time.Time_Span_Zero);

private
   pragma SPARK_Mode (Off);

   type CPU_Time is new Ada.Real_Time.Time;

   function As_Real_Time (T : CPU_Time) return Ada.Real_Time.Time is
     (Ada.Real_Time.Time (T));

   CPU_Time_First : constant CPU_Time  := CPU_Time (Ada.Real_Time.Time_First);
   CPU_Time_Last  : constant CPU_Time  := CPU_Time (Ada.Real_Time.Time_Last);

   CPU_Tick : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Tick;

   pragma Import (Intrinsic, "<");
   pragma Import (Intrinsic, "<=");
   pragma Import (Intrinsic, ">");
   pragma Import (Intrinsic, ">=");

end Ada.Execution_Time;
