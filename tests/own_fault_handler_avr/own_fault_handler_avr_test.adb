with Ada.Text_IO;
with Avr_Faults;

procedure Own_Fault_Handler_Avr_Test is
   Turns : Natural := 0 with Volatile;
begin
   Avr_Faults.Start;

   --  About a second at 16 MHz; the timer needs 4 ms

   for J in 1 .. 100 loop
      for K in 1 .. 10_000 loop
         Turns := K;
      end loop;
   end loop;
   Ada.Text_IO.Put_Line ("still running");
end Own_Fault_Handler_Avr_Test;
