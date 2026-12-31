with Ada.Exceptions;

package Last_Chance is

   procedure Handle (Except : Ada.Exceptions.Exception_Occurrence)
     with Export, Convention => C, No_Return,
          External_Name => "__gnat_last_chance_handler";

end Last_Chance;
