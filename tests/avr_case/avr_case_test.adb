with Checks;
with Steps;

procedure Avr_Case_Test is

   Before : Integer := 1234 with Volatile;
   --  The table must not be in the place of .data or .bss

   function Expected (Number : Natural) return Integer is
     (case Number is
         when 0 => 7, when 1 => 14, when 2 => 11, when 3 => 6, when 4 => 3,
         when 5 => 97, when 6 => 103, when 7 => 13, when 8 => 39,
         when 9 => 39, when others => -1);

   Right : Boolean := True;
begin
   for Number in 0 .. 10 loop
      Steps.Step (Number);
      Right := Right and then Steps.Done = Expected (Number);
   end loop;
   Checks.Check (Right, "every branch of a case");
   Checks.Check (Before = 1234, "a variable with a value");
   Checks.Finish;
end Avr_Case_Test;
