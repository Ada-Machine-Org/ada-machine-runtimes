with Ada.Text_IO;
with My_Handler;
pragma Unreferenced (My_Handler);

procedure Own_Last_Chance is
   Divisor : Integer := 0 with Volatile, Export;
begin
   Ada.Text_IO.Put_Line (Integer'Image (10 / Divisor));
   Ada.Text_IO.Put_Line ("after");
end Own_Last_Chance;
