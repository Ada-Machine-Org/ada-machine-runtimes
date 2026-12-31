with Ada.Text_IO;
with Interrupt_Line;
with System; use type System.Address;

package body Line_Faults is

   ------------
   -- Handle --
   ------------

   procedure Handle (Report : Fault_Reports.Report) is
   begin
      Ada.Text_IO.Put_Line ("own fault handler");

      if not Interrupt_Line.Is_Right (Report) then
         Ada.Text_IO.Put_Line ("FAILED: number or status");
      end if;

      if Report.Data_Address /= System.Null_Address then
         Ada.Text_IO.Put_Line ("FAILED: a data address");
      end if;

      Ada.Text_IO.Put_Line ("the report is checked");
   end Handle;

end Line_Faults;
