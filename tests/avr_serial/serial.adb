with Console_FIFO;
with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Serial is

   UCSR0B : Unsigned_8 with Volatile, Import, Address => To_Address (16#C1#);
   UBRR0  : Unsigned_16 with Volatile, Import, Address => To_Address (16#C4#);
   UDR0   : Unsigned_8 with Volatile, Import, Address => To_Address (16#C6#);

   Transmitter : constant := 16#08#;  --  TXEN0
   Interrupt   : constant := 16#20#;  --  UDRIE0

   procedure Open is
   begin
      UBRR0  := 103;
      UCSR0B := Transmitter;
   end Open;

   procedure Flush is
   begin
      UCSR0B := Transmitter + Interrupt;
   end Flush;

   procedure Send_Next is
      Data : Console_FIFO.Byte_Array (1 .. 1);
      Last : Integer;
   begin
      Console_FIFO.Read (Data, Last);
      if Last = 1 then
         UDR0 := Data (1);
      else
         --  The buffer is empty: no more interrupts until the next Flush
         UCSR0B := Transmitter;
      end if;
   end Send_Next;

end Serial;
