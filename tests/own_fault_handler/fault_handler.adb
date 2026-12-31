with Ada.Text_IO;
with Expected;
with Nowhere;
with System.Storage_Elements; use System.Storage_Elements;

package body Fault_Handler is

   Value : Integer := 0 with Volatile;

   procedure Check (Right : Boolean; What : String);

   -----------
   -- Check --
   -----------

   procedure Check (Right : Boolean; What : String) is
   begin
      if not Right then
         Ada.Text_IO.Put_Line ("FAILED: " & What);
      end if;
   end Check;

   ----------
   -- Fail --
   ----------

   procedure Fail is
   begin
      Read_Nowhere;
      Ada.Text_IO.Put_Line ("still running");
   end Fail;

   ------------
   -- Handle --
   ------------

   procedure Handle (Report : Fault_Reports.Report) is
   begin
      Ada.Text_IO.Put_Line ("own fault handler");

      Check (Expected.Is_Right (Report, Nowhere.Address),
             "number, status or address");
      Check (Report.PC - Read_Nowhere'Address in 0 .. 40, "the place");
      Check (Report.Caller - Fail'Address in 1 .. 40, "the caller");

      Ada.Text_IO.Put_Line ("the report is checked");
      Fail;
   end Handle;

   ------------------
   -- Read_Nowhere --
   ------------------

   procedure Read_Nowhere is
      Wrong : Integer with Volatile, Import, Address => Nowhere.Address;
   begin
      Value := Wrong;
   end Read_Nowhere;

end Fault_Handler;
