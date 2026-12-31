with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Handlers is

   TIMSK1 : Unsigned_8
     with Volatile, Import, Address => To_Address (16#6F#);
   TCCR1B : Unsigned_8
     with Volatile, Import, Address => To_Address (16#81#);

   procedure Start is
   begin
      TCCR1B := 1;
      TIMSK1 := 1;
   end Start;

   procedure Overflow is
   begin
      Count := Count + 1;
      Large := Large + 1;
   end Overflow;

end Handlers;
