with Ada.Text_IO;
with Fault_Handler;

procedure Own_Fault_Handler_Test is
begin
   Ada.Text_IO.Put_Line ("start");
   Fault_Handler.Fail;
end Own_Fault_Handler_Test;
