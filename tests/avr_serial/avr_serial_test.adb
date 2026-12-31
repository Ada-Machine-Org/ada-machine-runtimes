with Ada.Text_IO;
with Checks;
with Console_FIFO;
with Interfaces; use Interfaces;
with Serial;

procedure Avr_Serial_Test is

   Waiting : Unsigned_16 with Volatile;

   procedure Send (Text : String; Name : String) is
      Rounds : Unsigned_32 := 0;
   begin
      Ada.Text_IO.Put_Line (Text);
      Serial.Flush;
      while Console_FIFO.Available > 0 and then Rounds < 1_000_000 loop
         Rounds := Rounds + 1;
      end loop;

      --  The UART still sends the last characters. Then the handler is off,
      --  and the text of the check stays in the buffer for the simulator.
      Waiting := 0;
      while Waiting < 20_000 loop
         Waiting := Waiting + 1;
      end loop;
      Checks.Check (Rounds < 1_000_000, Name);
   end Send;

begin
   Serial.Open;
   Send ("hello", "the handler empties the buffer");
   Send ("hello again", "and once more");
   Checks.Finish;
end Avr_Serial_Test;
