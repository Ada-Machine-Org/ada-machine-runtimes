with Ada.Text_IO;

package body Local_Exceptions is

   procedure Try is
   begin
      Ada.Text_IO.Put_Line ("local exception");
   end Try;

end Local_Exceptions;
