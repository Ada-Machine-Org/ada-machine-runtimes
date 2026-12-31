with Ada.Real_Time;           use Ada.Real_Time;
with Ada.Task_Identification; use Ada.Task_Identification;
with Ada.Text_IO;
with Nowhere;

package body Task_Faults is

   ------------
   -- Handle --
   ------------

   procedure Handle (Report : Fault_Reports.Report) is
      pragma Unreferenced (Report);
      Before : constant Natural := Turns;
      Start  : constant Time := Clock;
   begin
      if Current_Task = Loser'Identity then
         Ada.Text_IO.Put_Line ("the task is known");
      else
         Ada.Text_IO.Put_Line ("FAILED: another task");
      end if;

      while Clock < Start + Milliseconds (10) loop
         null;
      end loop;

      if Turns = Before then
         Ada.Text_IO.Put_Line ("the others stand still");
      else
         Ada.Text_IO.Put_Line ("FAILED: another task goes on");
      end if;
      Ada.Text_IO.Put_Line ("end of the handler");
   end Handle;

   task body Other is
      Next : Time := Clock;
   begin
      loop
         Next := Next + Milliseconds (1);
         delay until Next;
         Turns := Turns + 1;
      end loop;
   end Other;

   task body Loser is
      Wrong : Integer
        with Volatile, Import,
             Address => Nowhere.Address;
      Value : Integer;
   begin
      delay until Clock + Milliseconds (20);
      if Turns = 0 then
         Ada.Text_IO.Put_Line ("FAILED: the other task did not run");
      end if;
      Value := Wrong;
      Ada.Text_IO.Put_Line ("still running" & Value'Image);

      loop
         delay until Time_Last;
      end loop;
   end Loser;

end Task_Faults;
