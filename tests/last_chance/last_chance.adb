with Ada.Text_IO;

--  Ends with a run-time check that fails

procedure Last_Chance is
   type Index is range 1 .. 3;
   type Numbers is array (Index) of Integer;

   Item  : Numbers := (others => 7) with Volatile;
   Where : Integer := 4 with Volatile, Export;
begin
   Ada.Text_IO.Put_Line ("before");

   Item (Index (Where)) := 1;

   Ada.Text_IO.Put_Line ("after");
end Last_Chance;
