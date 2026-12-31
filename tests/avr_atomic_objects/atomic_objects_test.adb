with Checks;
with Interfaces; use Interfaces;
with Objects;

procedure Atomic_Objects_Test is
   Good : Boolean := True;
begin
   Objects.Start;

   while Objects.Count < 200 loop
      Good := Good
        and then Objects.Half in 16#00FF# | 16#0100#
        and then Objects.Whole in 16#00FF_FFFF# | 16#0100_0000#;
   end loop;

   Checks.Check (Good, "no value is mixed from two");
   Checks.Finish;
end Atomic_Objects_Test;
