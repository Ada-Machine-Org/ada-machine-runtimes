--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  What an application may conclude from Ada.Real_Time

pragma Partition_Elaboration_Policy (Sequential);

with Ada.Real_Time; use Ada.Real_Time;

package Real_Time_Client with SPARK_Mode is

   procedure Next_Release (Period_Ms : Positive; Next : out Time)
     with Always_Terminates,
          Post => Next >= Time_Of (0, Time_Span_Zero);
   --  When a periodic task starts for the second time

   procedure Measure (Start : Time; Seconds : out Duration)
     with Always_Terminates,
          Pre  => Start >= Time_Of (0, Time_Span_Zero),
          Post => Seconds >= 0.0;
   --  How long ago Start was, 0.0 if it is in the future

   type Day_Count is range 0 .. 104_166;

   procedure Uptime (Days : out Day_Count; Rest : out Time_Span)
     with Always_Terminates,
          Post => Rest >= Time_Span_Zero and then Rest < Minutes (24 * 60);
   --  How long the program has been running

   procedure Conversions (N : Integer; Span : Time_Span)
     with Always_Terminates;
   --  GNATprove knows these without a contract. They hold for every number of
   --  ticks in a second.

end Real_Time_Client;
