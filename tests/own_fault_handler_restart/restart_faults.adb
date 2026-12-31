with Ada.Text_IO;
with Nowhere;

package body Restart_Faults is

   procedure Fail is
      Wrong : Integer
        with Volatile, Import,
             Address => Nowhere.Address;
      Value : Integer;
   begin
      Value := Wrong;
      Ada.Text_IO.Put_Line ("FAILED: still running" & Value'Image);
   end Fail;

   procedure Handle (Report : Fault_Reports.Report) is
      pragma Unreferenced (Report);
      use type Interfaces.Unsigned_32;
   begin
      if Runs = First then
         Runs := Second;
         return;
      end if;

      Runs := Last;
      Fail;
   end Handle;

end Restart_Faults;
