with Interfaces.C;
with System;

package Light_Handler is

   procedure Handle (Message : System.Address; Line : Interfaces.C.int)
     with Export, Convention => C, No_Return,
          External_Name => "__gnat_last_chance_handler";
   --  Takes the place of the handler of the runtime

   Divisor : Integer := 0 with Volatile;

   task Loser;

end Light_Handler;
