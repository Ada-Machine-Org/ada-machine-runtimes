with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Handlers is

   CTRLA : Unsigned_8
     with Volatile, Import, Address => To_Address (16#A00#);
   INTCTRL : Unsigned_8
     with Volatile, Import, Address => To_Address (16#A0A#);
   INTFLAGS : Unsigned_8
     with Volatile, Import, Address => To_Address (16#A0B#);

   procedure Start is
   begin
      INTCTRL := 1;
      CTRLA := 1;
   end Start;

   procedure Overflow is
   begin
      Count := Count + 1;
      Large := Large + 1;
      INTFLAGS := 1;
   end Overflow;

end Handlers;
