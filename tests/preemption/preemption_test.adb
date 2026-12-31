with Checks;
with Jobs;
with Signals;
with Software_Interrupts;
with Work;

procedure Preemption_Test is
   Good : Boolean := True;
   N    : Natural := 0;
begin
   Jobs.Go;

   while Jobs.Rounds < 300 loop
      N    := N + 1;
      Good := Good and then Work.Recursion (N mod 20, N);
   end loop;

   Checks.Check (Good, "the main program");
   Checks.Check (Jobs.Errors = 0, "tasks");
   Checks.Check (Signals.Low.Right and then Signals.High.Right, "handlers");
   Checks.Check (Signals.Low.Count > 100, "interrupts");

   pragma Warnings (Off, "condition is always*");
   if Software_Interrupts.Two_Interrupts then
      Checks.Check
        (Signals.High.Count > 100 and then Signals.High.Nested > 50,
         "a handler interrupts another");
   end if;
   pragma Warnings (On, "condition is always*");

   Checks.Finish;
end Preemption_Test;
