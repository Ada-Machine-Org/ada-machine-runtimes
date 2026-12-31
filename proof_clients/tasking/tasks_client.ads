--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  What an application may conclude from Ada.Task_Identification,
--  Ada.Synchronous_Task_Control and System.Multiprocessors

pragma Partition_Elaboration_Policy (Sequential);

with Ada.Synchronous_Task_Control; use Ada.Synchronous_Task_Control;
with Ada.Task_Identification;      use Ada.Task_Identification;

package Tasks_Client with SPARK_Mode is

   Start : Suspension_Object;

   procedure Wake (On : Boolean)
     with Always_Terminates, Global => (In_Out => Start);

   procedure Self_Test (Alive : out Boolean)
     with Always_Terminates;

   procedure Identities (A, B, C : Task_Id)
     with Always_Terminates;

   procedure Processors
     with Always_Terminates;

end Tasks_Client;
