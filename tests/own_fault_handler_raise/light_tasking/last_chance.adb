with Raise_Faults;

package body Last_Chance is

   procedure Handle (Message : System.Address; Line : Interfaces.C.int) is
      pragma Unreferenced (Message, Line);
   begin
      Raise_Faults.Stop_Task;
   end Handle;

end Last_Chance;
