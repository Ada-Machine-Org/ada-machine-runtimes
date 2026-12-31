with Ada.Real_Time;           use Ada.Real_Time;
with Ada.Task_Identification; use Ada.Task_Identification;
with Ada.Text_IO;
with System.Machine_Reset;

package body Light_Handler is

   procedure Handle (Message : System.Address; Line : Interfaces.C.int) is
      pragma Unreferenced (Message, Line);
   begin
      if Current_Task = Loser'Identity then
         Ada.Text_IO.Put_Line ("only this task stops");

         loop
            delay until Time_Last;
         end loop;
      end if;

      Ada.Text_IO.Put_Line ("the program stops");
      System.Machine_Reset.Stop;
   end Handle;

   task body Loser is
   begin
      delay until Clock + Milliseconds (20);
      Divisor := 10 / Divisor;
      Ada.Text_IO.Put_Line ("after the error in the task");
   end Loser;

end Light_Handler;
