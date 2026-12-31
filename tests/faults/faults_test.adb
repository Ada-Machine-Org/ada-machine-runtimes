with Ada.Text_IO;         use Ada.Text_IO;
with System.Machine_Code; use System.Machine_Code;

procedure Faults_Test is

   procedure Dive (Depth : Natural) with No_Inline;

   procedure Dive (Depth : Natural) is
   begin
      if Depth = 0 then
         Asm ("ill", Volatile => True);   --  Cause 0, illegal instruction
      else
         Dive (Depth - 1);
      end if;

      Put_Line ("still running");
   end Dive;

begin
   Put_Line ("start");
   Dive (12);
end Faults_Test;
