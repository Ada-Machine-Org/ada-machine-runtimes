with Ada.Text_IO;

package body Simple_Faults is

   procedure Handle (Report : Fault_Reports.Report) is
      pragma Unreferenced (Report);
   begin
      Ada.Text_IO.Put_Line ("own fault handler");
   end Handle;

end Simple_Faults;
