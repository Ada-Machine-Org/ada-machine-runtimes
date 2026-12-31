with Ada.Text_IO;
with Interrupt_Line;
with Line_Faults;
pragma Unreferenced (Line_Faults);

procedure Own_Fault_Handler_Line_Test is
   Count : Integer := 0 with Volatile;
begin
   Ada.Text_IO.Put_Line ("start");
   Interrupt_Line.Request;

   for J in 1 .. 100_000 loop
      Count := Count + 1;
   end loop;

   Ada.Text_IO.Put_Line ("still running");
end Own_Fault_Handler_Line_Test;
