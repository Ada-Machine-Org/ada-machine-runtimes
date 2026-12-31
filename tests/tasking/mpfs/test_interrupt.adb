with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Test_Interrupt is

   Base : constant := 16#0300_0000#;

   Control        : Unsigned_32
     with Volatile, Import, Address => To_Address (Base);
   Next_Config    : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 4);
   Next_Bytes_Low : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 8);
   Next_Bytes_Top : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 12);
   Next_To_Low    : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16);
   Next_To_Top    : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 20);
   Next_From_Low  : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 24);
   Next_From_Top  : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 28);

   Claim       : constant := 2 ** 0;
   Run         : constant := 2 ** 1;
   Done_Enable : constant := 2 ** 14;

   Source, Copy : Unsigned_64 := 0 with Volatile;

   protected body Handler is

      entry Wait when Seen is
      begin
         Seen := False;
      end Wait;

      function Count return Natural is (N);

      procedure Handle is
      begin
         Control := 0;
         if Copy = Source then
            N := N + 1;
         end if;
         Seen := True;
      end Handle;

   end Handler;

   procedure Trigger is
      From : constant Unsigned_64 :=
        Unsigned_64 (To_Integer (Source'Address));
      To   : constant Unsigned_64 := Unsigned_64 (To_Integer (Copy'Address));
   begin
      Source := Source + 16#0123_4567_89AB_CDEF#;
      Control := Claim;
      Next_Config    := 16#3300_0000#;   --  8 bytes at a time
      Next_Bytes_Low := 8;
      Next_Bytes_Top := 0;
      Next_To_Low    := Unsigned_32 (To and 16#FFFF_FFFF#);
      Next_To_Top    := Unsigned_32 (Shift_Right (To, 32));
      Next_From_Low  := Unsigned_32 (From and 16#FFFF_FFFF#);
      Next_From_Top  := Unsigned_32 (Shift_Right (From, 32));
      Control := Claim or Run or Done_Enable;
   end Trigger;

end Test_Interrupt;
