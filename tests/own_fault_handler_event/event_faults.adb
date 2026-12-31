with Ada.Real_Time;           use Ada.Real_Time;
with Ada.Text_IO;
with Nowhere;
with System.Storage_Elements; use System.Storage_Elements;

package body Event_Faults is

   Divisor : Integer := 0 with Volatile;

   procedure Fail with No_Inline;

   ----------
   -- Fail --
   ----------

   procedure Fail is
      Wrong : Integer
        with Volatile, Import,
             Address => Nowhere.Address;
   begin
      Divisor := Wrong;
      Ada.Text_IO.Put_Line ("still running");
   end Fail;

   ------------
   -- Handle --
   ------------

   procedure Handle (Report : Fault_Reports.Report) is
   begin
      Ada.Text_IO.Put_Line ("own fault handler");

      if Report.PC - Fail'Address not in 0 .. 40 then
         Ada.Text_IO.Put_Line ("FAILED: the place");
      end if;

      Divisor := 1 / Divisor;
      Ada.Text_IO.Put_Line ("FAILED: no exception");
   end Handle;

   ---------------
   -- Stop_Task --
   ---------------

   procedure Stop_Task is
   begin
      Ada.Text_IO.Put_Line ("only this task stops");

      loop
         delay until Time_Last;
      end loop;
   end Stop_Task;

   ------------
   -- Object --
   ------------

   protected body Object is
      procedure Fails (Event : in out Timing_Event) is
         pragma Unreferenced (Event);
      begin
         Fail;
      end Fails;
   end Object;

end Event_Faults;
