--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  What an application may conclude from Ada.Execution_Time

pragma Partition_Elaboration_Policy (Sequential);

with Ada.Execution_Time;            use Ada.Execution_Time;
with Ada.Interrupts;
with Ada.Real_Time;                 use Ada.Real_Time;

package CPU_Time_Client with SPARK_Mode is

   procedure Budget_Left (Budget : Time_Span; Left : out Time_Span)
     with Always_Terminates,
          Pre  => Budget >= Time_Span_Zero and then Budget <= Seconds (3_600),
          Post => Left <= Budget and then Left >= Time_Span_Zero;
   --  What is left of the time that the calling task may use in all

   procedure Order (A, B : CPU_Time; D : Time_Span)
     with Always_Terminates;

   procedure Copy (A : CPU_Time; B : out CPU_Time)
     with Always_Terminates,
          Post => A <= B and then B <= A;
   --  In two parts, as for a message. This works for every value.

   procedure Restore (SC : Seconds_Count; A : out CPU_Time)
     with Always_Terminates,
          Pre  => SC <= 9_000_000_000,
          Post => A >= Time_Of (0);
   --  Seconds from a message. The precondition is needed: Time_Of raises
   --  Constraint_Error for a number that is far too large.

   procedure Interrupt_Load
     (Interrupt : Ada.Interrupts.Interrupt_ID; Share : out Duration)
     with Always_Terminates,
          Post => Share >= 0.0;
   --  Seconds in the handler of Interrupt

end CPU_Time_Client;
