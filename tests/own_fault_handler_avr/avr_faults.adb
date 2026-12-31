with Ada.Text_IO;
with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Avr_Faults is

   TIMSK1 : Unsigned_8
     with Volatile, Import, Address => To_Address (16#6F#);
   TCCR1B : Unsigned_8
     with Volatile, Import, Address => To_Address (16#81#);

   procedure Handle (Report : Fault_Reports.Report) is
      pragma Unreferenced (Report);
   begin
      Ada.Text_IO.Put_Line ("own fault handler");
   end Handle;

   procedure Start is
   begin
      TCCR1B := 1;
      TIMSK1 := 1;
   end Start;

end Avr_Faults;
