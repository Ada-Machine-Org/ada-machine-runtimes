with Raise_Faults;

package body Last_Chance is

   procedure Handle (Except : Ada.Exceptions.Exception_Occurrence) is
      pragma Unreferenced (Except);
   begin
      Raise_Faults.Stop_Task;
   end Handle;

end Last_Chance;
