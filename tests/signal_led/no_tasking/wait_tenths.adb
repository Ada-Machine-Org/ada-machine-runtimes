with Interfaces; use Interfaces;
with Board_LED;

procedure Wait_Tenths (Count : Positive) is
   Turn : Unsigned_32 := 0 with Volatile;
begin
   for J in 1 .. Count loop
      Turn := 0;
      while Turn < Board_LED.Turns_Per_Tenth loop
         Turn := Turn + 1;
      end loop;
   end loop;
end Wait_Tenths;
