with Ada.Text_IO;
with Interfaces;              use Interfaces;
with Simple_Faults;
pragma Unreferenced (Simple_Faults);
with System.Storage_Elements; use System.Storage_Elements;

procedure Own_Fault_Handler_Return_Test is
   NVIC_ISER : Unsigned_32
     with Volatile, Import, Address => To_Address (16#E000_E100#);
   NVIC_ISPR : Unsigned_32
     with Volatile, Import, Address => To_Address (16#E000_E200#);
begin
   Ada.Text_IO.Put_Line ("start");
   NVIC_ISER := 1;
   NVIC_ISPR := 1;

   for J in 1 .. 1000 loop
      exit when NVIC_ISER = 0;
   end loop;

   Ada.Text_IO.Put_Line ("still running");
end Own_Fault_Handler_Return_Test;
