with System;

package Low_Ceiling is

   protected Object with Priority => System.Priority'First is
      procedure Change;
   private
      Value : Integer := 0;
   end Object;

end Low_Ceiling;
