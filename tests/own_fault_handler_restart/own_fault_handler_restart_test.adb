with Ada.Text_IO;
with Restart_Faults; use Restart_Faults;

--  First run: the handler returns. Second run: the handler fails. The third run
--  reports that the chip restarted both times.

procedure Own_Fault_Handler_Restart_Test is
begin
   case Runs is
      when Second =>
         Fail;
      when Last =>
         Ada.Text_IO.New_Line;
         --  Who reads the console may have the rest of a line of the last run
         Ada.Text_IO.Put_Line ("DONE");
      when others =>
         Runs := First;
         Fail;
   end case;
end Own_Fault_Handler_Restart_Test;
