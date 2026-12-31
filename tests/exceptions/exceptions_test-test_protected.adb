separate (Exceptions_Test)
procedure Test_Protected is

   --  A protected action that raises must give the object back

begin
   for I in 1 .. 3 loop
      begin
         Shared.Object.Fail;
      exception
         when Local_Error => null;
      end;
      begin
         Shared.Object.Fail_In_Entry;
      exception
         when Program_Error => null;
      end;
   end loop;
   Check (Shared.Object.Count = 6, "protected action");
end Test_Protected;
