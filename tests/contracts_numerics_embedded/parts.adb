with Checks;

package body Parts is

   All_Good : Boolean := True;

   -----------
   -- Check --
   -----------

   procedure Check (Good : Boolean; Name : String) is
   begin
      if not Good then
         All_Good := False;
         Checks.Check (False, Name);
      end if;
   end Check;

   -----------------
   -- Finish_Part --
   -----------------

   procedure Finish_Part (Name : String) is
   begin
      Checks.Check (All_Good, Name);
      All_Good := True;
   end Finish_Part;

end Parts;
