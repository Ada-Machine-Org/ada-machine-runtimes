package Shared is

   protected Object is
      procedure Fail;
      entry Fail_In_Entry;
      function Count return Natural;
   private
      Value : Natural := 0;
      Open  : Boolean := True;
   end Object;

end Shared;
