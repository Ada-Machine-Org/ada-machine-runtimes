with Ada.Exceptions;            use Ada.Exceptions;
with Ada.Finalization;
with Ada.Text_IO;
with Ada.Unchecked_Deallocation;
with Checks;
with Tracked;                   use Tracked;

procedure Finalization_Test is

   Error : exception;

   procedure Compare (Expected, Name : String);
   --  Checks the log and clears it

   procedure Compare (Expected, Name : String) is
   begin
      Checks.Check (Log = Expected, Name);
      if Log /= Expected then
         Ada.Text_IO.Put_Line ("  " & Log);
      end if;
      Clear;
   end Compare;

   procedure Fail (Really : Boolean) with No_Inline;
   procedure Fail (Really : Boolean) is
   begin
      if Really then
         raise Error with "from Fail";
      end if;
   end Fail;

   procedure Nested (Raising : Boolean) with No_Inline;
   procedure Nested (Raising : Boolean) is
      A : Guard ('A');
      pragma Unreferenced (A);
   begin
      declare
         B : Guard ('B');
         C : Guard ('C');
         pragma Unreferenced (B, C);
      begin
         Fail (Raising);
      end;
      declare
         D : Guard ('D');
         pragma Unreferenced (D);
      begin
         null;
      end;
   end Nested;

   procedure Handler_Runs_After_Inner_Scopes with No_Inline;
   procedure Handler_Runs_After_Inner_Scopes is
      A : Guard ('A');
      pragma Unreferenced (A);
   begin
      declare
         B : Guard ('B');
         pragma Unreferenced (B);
      begin
         Fail (True);
      end;
   exception
      when Error =>
         declare
            H : Guard ('H');
            pragma Unreferenced (H);
         begin
            null;
         end;
   end Handler_Runs_After_Inner_Scopes;

   function Build (Name : Character) return Value with No_Inline;
   function Build (Name : Character) return Value is
     (Ada.Finalization.Controlled with Name => Name);

   procedure Partly with No_Inline;
   procedure Partly is
      A : Guard ('A');
      F : Failing_Start;
      B : Guard ('B');
      pragma Unreferenced (A, F, B);
   begin
      null;
   end Partly;

   Total : Natural := 0;
begin
   Nested (False);
   Compare ("ABCcbDda", "normal end");

   begin
      Nested (True);
   exception
      when Error => null;
   end;
   Compare ("ABCcba", "end by an exception");

   Handler_Runs_After_Inner_Scopes;
   Compare ("ABbHha", "scopes inside of the handler's");

   declare
      P : Pair;
      pragma Unreferenced (P);
   begin
      null;
   end;
   Compare ("XYyx", "components");

   Loop_With_Exit :
   for I in 1 .. 3 loop
      declare
         L : Guard ('L');
         pragma Unreferenced (L);
      begin
         exit Loop_With_Exit when I = 2;
         Total := Total + I;
      end;
   end loop Loop_With_Exit;
   Compare ("LlLl", "exit from a loop");

   declare
      One : Value := Build ('1');
      Two : Value := Build ('2');
      pragma Volatile (One);
      pragma Volatile (Two);
   begin
      Clear;
      Two := One;          --  finalizes Two, copies, adjusts
      One.Name := '3';
   end;
   Compare ("2+13", "assignment");

   declare
      type Access_Guard is access Guard;
      procedure Free is new Ada.Unchecked_Deallocation (Guard, Access_Guard);
      P : Access_Guard := new Guard ('P');
      Q : constant Access_Guard := new Guard ('Q');
      pragma Unreferenced (Q);
   begin
      Free (P);
   end;
   Compare ("PQpq", "allocated objects");

   begin
      declare
         A : Guard ('A');
         F : Failing;
         B : Guard ('B');
         pragma Unreferenced (A, F, B);
      begin
         null;
      end;
      Checks.Check (False, "Finalize raises");
   exception
      when E : Program_Error =>
         Checks.Check
           (Exception_Message (E)'Length > 0, "Finalize raises");
   end;
   Compare ("ABb!a", "the others after that");

   begin
      Partly;
   exception
      when E : Constraint_Error =>
         Checks.Check
           (Exception_Message (E) = "in Initialize", "Initialize raises");
   end;
   Compare ("A?a", "only what is initialized");

   Checks.Finish;
end Finalization_Test;
