--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  A task that looks at its own identity and clock

with Ada.Synchronous_Task_Control; use Ada.Synchronous_Task_Control;
with Ada.Task_Identification;      use Ada.Task_Identification;

package Second_Task is

   Go, Ready : Suspension_Object;

   Id : Task_Id := Null_Task_Id;
   --  Current_Task of the task, when Ready is true

   Clock_In_Bounds : Boolean := False;
   --  What the task found, when Ready is true

   function In_Bounds (T : Task_Id) return Boolean;
   --  Whether the clock of T is within its contract, and not behind itself

   task Worker;

end Second_Task;
