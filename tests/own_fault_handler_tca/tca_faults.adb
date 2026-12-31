with Ada.Text_IO;
with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Tca_Faults is

   CTRLA : Unsigned_8
     with Volatile, Import, Address => To_Address (16#A00#);
   INTCTRL : Unsigned_8
     with Volatile, Import, Address => To_Address (16#A0A#);
   SREG : Unsigned_8
     with Volatile, Import, Address => To_Address (16#3F#);

   procedure Handle (Report : Fault_Reports.Report) is
      pragma Unreferenced (Report);
      Flags : constant Unsigned_8 := SREG;
   begin
      if Flags >= 16#80# then
         Ada.Text_IO.Put_Line ("FAILED: interrupts are enabled");
      end if;

      Ada.Text_IO.Put_Line ("own fault handler");
   end Handle;

   procedure Start is
   begin
      INTCTRL := 1;
      CTRLA := 1;
   end Start;

end Tca_Faults;
