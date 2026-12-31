with Ada.Real_Time;           use Ada.Real_Time;
with Ada.Task_Identification; use Ada.Task_Identification;
with Ada.Text_IO;
with System.Machine_Reset;

package body Task_Handler is

   procedure Handle (Except : Ada.Exceptions.Exception_Occurrence) is
   begin
      Ada.Text_IO.Put_Line
        ("own handler: " & Ada.Exceptions.Exception_Name (Except) & ", "
         & Ada.Exceptions.Exception_Message (Except));

      if Current_Task = Loser'Identity then
         Ada.Text_IO.Put_Line ("only this task stops");

         loop
            delay until Time_Last;
         end loop;
      end if;

      Ada.Text_IO.Put_Line ("the program stops");
      System.Machine_Reset.Stop;
   end Handle;

   procedure Work is
   begin
      raise Lost with "from " & (if Current_Task = Loser'Identity then "the task" else "main");
   end Work;

   task body Loser is
   begin
      delay until Clock + Milliseconds (20);
      Work;
   end Loser;

end Task_Handler;
