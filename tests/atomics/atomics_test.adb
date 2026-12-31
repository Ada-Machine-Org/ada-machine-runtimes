with Ada.Text_IO;
with Atomics_On;
with Checks;
with Interfaces;

procedure Atomics_Test is
   package On_8  is new Atomics_On (Interfaces.Unsigned_8, "8 bits");
   package On_16 is new Atomics_On (Interfaces.Unsigned_16, "16 bits");
   package On_32 is new Atomics_On (Interfaces.Unsigned_32, "32 bits");
begin
   Ada.Text_IO.Put_Line ("hello");
   On_8.Run;
   On_16.Run;
   On_32.Run;
   Checks.Finish;
end Atomics_Test;
