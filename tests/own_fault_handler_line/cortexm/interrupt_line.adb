with Fault_Reports;           use Fault_Reports;
with System.Storage_Elements; use System.Storage_Elements;

package body Interrupt_Line is

   Line : constant := 5;

   NVIC_ISER : Word
     with Volatile, Import, Address => To_Address (16#E000_E100#);
   NVIC_ISPR : Word
     with Volatile, Import, Address => To_Address (16#E000_E200#);

   -------------
   -- Request --
   -------------

   procedure Request is
   begin
      NVIC_ISER := 2 ** Line;
      NVIC_ISPR := 2 ** Line;
   end Request;

   --------------
   -- Is_Right --
   --------------

   function Is_Right (R : Fault_Reports.Report) return Boolean is
     (R.Number = 16 + Line and then R.Status = 0);

end Interrupt_Line;
