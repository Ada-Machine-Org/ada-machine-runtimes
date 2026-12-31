with Ada.Text_IO;
with Instruction_Faults;
with Wrong_Instruction;
pragma Unreferenced (Instruction_Faults);

procedure Own_Fault_Handler_Instruction_Test is
begin
   Ada.Text_IO.Put_Line ("start");
   Wrong_Instruction.Run;
   Ada.Text_IO.Put_Line ("still running");
end Own_Fault_Handler_Instruction_Test;
