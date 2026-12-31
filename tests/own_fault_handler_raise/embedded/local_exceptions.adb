with Ada.Text_IO;

package body Local_Exceptions is

   procedure Fail with No_Inline;

   procedure Fail is
   begin
      raise Constraint_Error;
   end Fail;

   procedure Try is
   begin
      Fail;
   exception
      when Constraint_Error =>
         Ada.Text_IO.Put_Line ("local exception");
   end Try;

end Local_Exceptions;
