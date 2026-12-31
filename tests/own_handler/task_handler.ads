with Ada.Exceptions;

package Task_Handler is

   Lost : exception;

   procedure Handle (Except : Ada.Exceptions.Exception_Occurrence)
     with Export, Convention => C, No_Return,
          External_Name => "__gnat_last_chance_handler";
   --  Takes the place of the handler of the runtime

   procedure Work with No_Inline;
   --  Raises Lost

   task Loser;

end Task_Handler;
