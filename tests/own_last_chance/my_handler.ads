with Interfaces.C;
with System;

package My_Handler is

   procedure Handle (Message : System.Address; Line : Interfaces.C.int)
     with Export, Convention => C, No_Return,
          External_Name => "__gnat_last_chance_handler";

end My_Handler;
