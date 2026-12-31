with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Test_Interrupt is

   Number : constant Natural := Natural (Test_Interrupt_Number.Number);

   ISPR : Unsigned_32
     with Volatile, Import,
          Address => To_Address (16#E000_E200#
                                 + Integer_Address (4 * (Number / 32)));

   protected body Handler is

      entry Wait when Seen is
      begin
         Seen := False;
      end Wait;

      function Count return Natural is (N);

      procedure Handle is
      begin
         N    := N + 1;
         Seen := True;
      end Handle;

   end Handler;

   procedure Trigger is
   begin
      ISPR := Shift_Left (1, Number mod 32);
   end Trigger;

end Test_Interrupt;
