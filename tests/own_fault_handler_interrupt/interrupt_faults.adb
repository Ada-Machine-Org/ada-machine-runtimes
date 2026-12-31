with Ada.Text_IO;
with Nowhere;

package body Interrupt_Faults is

   procedure Fail with No_Inline;

   procedure Fail is
      Wrong : Integer
        with Volatile, Import,
             Address => Nowhere.Address;
      Value : Integer;
   begin
      Value := Wrong;
      Ada.Text_IO.Put_Line ("still running" & Value'Image);
   end Fail;

   procedure Handle (Report : Fault_Reports.Report) is
      pragma Unreferenced (Report);
   begin
      Ada.Text_IO.Put_Line ("own fault handler");
      Fail;
   end Handle;

   protected body Object is
      procedure Fails (Event : in out Timing_Event) is
         pragma Unreferenced (Event);
      begin
         Fail;
      end Fails;
   end Object;

end Interrupt_Faults;
