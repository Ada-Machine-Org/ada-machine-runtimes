with Ada.Text_IO;

procedure Overflow_Test is

   function Deeper (N : Integer) return Integer;
   pragma No_Inline (Deeper);

   ------------
   -- Deeper --
   ------------

   function Deeper (N : Integer) return Integer is
      Frame : array (1 .. 16) of Integer := (others => N) with Volatile;
   begin
      Frame (1) := Deeper (N + 1);
      return Frame (1) + Frame (N mod 16 + 1);
   end Deeper;

begin
   Ada.Text_IO.Put_Line ("hello");
   if Deeper (1) /= 0 then
      Ada.Text_IO.Put_Line ("FAILED");
   end if;
end Overflow_Test;
