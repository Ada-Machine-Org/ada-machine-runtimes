with Raisers;

package body Shared is

   protected body Object is

      procedure Fail is
      begin
         Value := Value + 1;
         raise Raisers.Local_Error;
      end Fail;

      entry Fail_In_Entry when Open is
      begin
         Value := Value + 1;
         raise Program_Error;
      end Fail_In_Entry;

      function Count return Natural is (Value);

   end Object;

end Shared;
