with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Objects is

   TIMSK1 : Unsigned_8
     with Volatile, Import, Address => To_Address (16#6F#);
   TCCR1B : Unsigned_8
     with Volatile, Import, Address => To_Address (16#81#);

   procedure Start is
   begin
      TCCR1B := 1;
      TIMSK1 := 1;
   end Start;

   --  Changes between two values that have no byte in common

   procedure Overflow is
   begin
      Half  := Half xor 16#01FF#;
      Whole := Whole xor 16#01FF_FFFF#;
      Count := Count + 1;
   end Overflow;

end Objects;
