with Checks;
with Climbers;
with Climbing;

procedure Exceptions_Deep is
   Good       : Boolean := True;
   Slow, Fast : Boolean;
   Count      : Natural := 0;
   Inside     : Natural;
begin
   Climbers.Wait_Until_Ready (Slow, Fast, Inside);
   Checks.Check (Slow, "the task that is interrupted");
   Checks.Check (Fast, "the task that interrupts");
   Checks.Check (Inside > 20, "exceptions while another is on its way");

   --  Not as deep as the tasks: the main program has the stack of the settings

   for Level in 0 .. 5 loop
      Good := Climbing.Survived (Level, 100 + Level, Count) and then Good;
   end loop;

   Checks.Check (Good and then Count = 6, "the main program");
   Checks.Finish;
end Exceptions_Deep;
