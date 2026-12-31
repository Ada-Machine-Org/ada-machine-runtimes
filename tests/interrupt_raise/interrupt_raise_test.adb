with Ada.Exceptions;
with Ada.Real_Time;               use Ada.Real_Time;
with Ada.Real_Time.Timing_Events; use Ada.Real_Time.Timing_Events;
with Checks;                      use Checks;
with Raisers;

procedure Interrupt_Raise_Test is
begin
   Set_Handler (Raisers.Event, Clock + Milliseconds (5),
                Raisers.Object.Handles'Access);
   delay until Clock + Milliseconds (20);
   Check (Raisers.Object.Handled, "raised and handled in an interrupt");

   for Round in 1 .. 5 loop
      Set_Handler (Raisers.Event, Clock + Milliseconds (5),
                   Raisers.Object.Propagates'Access);
      delay until Clock + Milliseconds (20);
   end loop;
   Check (Raisers.Object.Entered, "raised without a handler");
   Check (not Raisers.Object.Went_On, "nothing behind it is executed");

   begin
      raise Program_Error with "an older one";
   exception
      when Program_Error =>
         null;
   end;

   Set_Handler (Raisers.Event, Clock + Milliseconds (5),
                Raisers.Object.Opens'Access);
   begin
      Raisers.Object.Fails;
      Check (False, "raised in an entry, executed by an interrupt");
   exception
      when E : Raisers.Lost =>
         Check (Ada.Exceptions.Exception_Message (E) = "from the entry",
                "raised in an entry, executed by an interrupt");
   end;
   Finish;
end Interrupt_Raise_Test;
