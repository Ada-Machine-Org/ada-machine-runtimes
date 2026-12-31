with Ada.Synchronous_Task_Control; use Ada.Synchronous_Task_Control;
with Checks;                       use Checks;
with Contract_Checks;

--  The contracts of these units are not executed. Here they are, in a task,
--  because the images of random number generators need much secondary stack.

procedure Contracts_Embedded_Test is
begin
   Suspend_Until_True (Contract_Checks.Done);
   Finish;
end Contracts_Embedded_Test;
