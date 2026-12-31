with Event_Faults;

package body Last_Chance is

   procedure Handle (Message : System.Address; Line : Interfaces.C.int) is
      pragma Unreferenced (Message, Line);
   begin
      Event_Faults.Stop_Task;
   end Handle;

end Last_Chance;
