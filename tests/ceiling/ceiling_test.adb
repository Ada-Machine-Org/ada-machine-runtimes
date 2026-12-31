with Ada.Text_IO;
with Low_Ceiling;
with System;

procedure Ceiling_Test with Priority => System.Priority'First + 1 is
begin
   Ada.Text_IO.Put_Line ("before");
   Low_Ceiling.Object.Change;
   Ada.Text_IO.Put_Line ("after");
end Ceiling_Test;
