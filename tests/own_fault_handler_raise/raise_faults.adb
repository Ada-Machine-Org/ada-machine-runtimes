with Ada.Real_Time;                use Ada.Real_Time;
with Ada.Synchronous_Task_Control; use Ada.Synchronous_Task_Control;
with Ada.Text_IO;
with Local_Exceptions;
with Nowhere;

package body Raise_Faults is

   Wake : Suspension_Object;

   procedure Handle (Report : Fault_Reports.Report) is
      pragma Unreferenced (Report);
   begin
      Ada.Text_IO.Put_Line ("own fault handler");
      Local_Exceptions.Try;
      Set_True (Wake);
      Divisor := 1 / Divisor;
      Ada.Text_IO.Put_Line ("FAILED: no exception");
   end Handle;

   procedure Stop_Task is
   begin
      Ada.Text_IO.Put_Line ("only this task stops");

      loop
         delay until Time_Last;
      end loop;
   end Stop_Task;

   task body Other is
   begin
      Suspend_Until_True (Wake);
      Ada.Text_IO.Put_Line ("FAILED: another task runs");

      loop
         delay until Time_Last;
      end loop;
   end Other;

   task body Loser is
      Wrong : Integer
        with Volatile, Import,
             Address => Nowhere.Address;
   begin
      delay until Clock + Milliseconds (20);
      Divisor := Wrong;
      Ada.Text_IO.Put_Line ("still running");

      loop
         delay until Time_Last;
      end loop;
   end Loser;

end Raise_Faults;
