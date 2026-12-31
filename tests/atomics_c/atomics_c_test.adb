with Checks;
with Interfaces.C; use Interfaces.C;

procedure Atomics_C_Test is
   function Test_8  return unsigned with Import, Convention => C;
   function Test_16 return unsigned with Import, Convention => C;
   function Test_32 return unsigned with Import, Convention => C;
   --  The number of the first operation that is wrong, or 0

   function Test_Mask return unsigned with Import, Convention => C;
begin
   Checks.Check (Test_8 = 0, "8 bits");
   Checks.Check (Test_16 = 0, "16 bits");
   Checks.Check (Test_32 = 0, "32 bits");
   Checks.Check (Test_Mask = 0, "interrupt mask");
   Checks.Finish;
end Atomics_C_Test;
