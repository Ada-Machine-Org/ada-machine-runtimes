------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--         A D A . E X E C U T I O N _ T I M E . I N T E R R U P T S        --
--                                                                          --
--                                 S p e c                                  --
--                                                                          --
-- This specification is derived from the Ada Reference Manual for use with --
-- GNAT.  In accordance with the copyright of that document, you can freely --
-- copy and modify this specification,  provided that if you redistribute a --
-- modified version,  any changes that you have made are clearly indicated. --
--                                                                          --
------------------------------------------------------------------------------

--  This package implements ARM D.14.3 to provide access to the cpu time spent
--  in interrupt handlers.

--  Changed from the original: the postconditions and Always_Terminates have
--  been added.

--  Preconditions and postconditions in this unit are meant for analysis only,
--  not for run-time checking.

pragma Assertion_Policy (Pre   => Ignore,
                         Post  => Ignore,
                         Ghost => Ignore);

with Ada.Interrupts;
with Ada.Real_Time;

package Ada.Execution_Time.Interrupts with
  SPARK_Mode,
  Always_Terminates
is

   function Clock (Interrupt : Ada.Interrupts.Interrupt_ID) return CPU_Time
   with
     Volatile_Function,
     Global => Ada.Real_Time.Clock_Time,
     Pre    => Separate_Interrupt_Clocks_Supported,
     Post   =>
       As_Real_Time (Clock'Result) >=
         Ada.Real_Time.Time_Of (0, Ada.Real_Time.Time_Span_Zero)
       and then As_Real_Time (Clock'Result) <=
         Ada.Real_Time.Time_Of (9_000_000_000, Ada.Real_Time.Time_Span_Zero);

   function Supported (Interrupt : Ada.Interrupts.Interrupt_ID) return Boolean
   with
     Global => null,
     Post   => Supported'Result;

end Ada.Execution_Time.Interrupts;
