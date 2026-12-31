with Ada.Text_IO;
with System; use type System.Address;
with Wrong_Instruction;

package body Instruction_Faults is

   Place : Integer
     with Import, Convention => C, External_Name => "wrong_instruction";
   --  Its address is the one of the instruction

   ------------
   -- Handle --
   ------------

   procedure Handle (Report : Fault_Reports.Report) is
   begin
      Ada.Text_IO.Put_Line ("own fault handler");

      if Report.PC /= Place'Address then
         Ada.Text_IO.Put_Line ("FAILED: the place");
      end if;

      if Report.Data_Address /= System.Null_Address then
         Ada.Text_IO.Put_Line ("FAILED: a data address");
      end if;

      if not Wrong_Instruction.Is_Right (Report) then
         Ada.Text_IO.Put_Line ("FAILED: number or status");
      end if;

      Ada.Text_IO.Put_Line ("the report is checked");
   end Handle;

end Instruction_Faults;
