with Interfaces;              use Interfaces;
pragma Warnings (Off, "*internal GNAT unit*");
pragma Warnings (Off, "*non-portable*");
with System.AVR_Timers;       use System.AVR_Timers;
with System.Storage_Elements; use System.Storage_Elements;

package body Test_Interrupt is

   --  ATmega64 and 128 have the registers and the bits the other way round

   Backwards : constant Boolean := not Is_TCA and then Match_Bit = 16;

   Bit : constant Unsigned_8 :=
     (if Backwards then Match_Bit / 2 else Match_Bit * 2);

   Compare : Unsigned_16
     with Volatile, Import,
          Address => To_Address
            (if Backwards then Compare_Address - 2 else Compare_Address + 2);
   Count   : Unsigned_16
     with Volatile, Import, Address => To_Address (Count_Address);
   Mask    : Unsigned_8
     with Volatile, Import, Address => To_Address (Mask_Address);
   Flags   : Unsigned_8
     with Volatile, Import, Address => To_Address (Flags_Address);

   protected body Handler is

      entry Wait when Seen is
      begin
         Seen := False;
      end Wait;

      function Count return Natural is (N);

      procedure Handle is
      begin
         Mask := Mask and not Bit;
         Flags := Bit;
         N    := N + 1;
         Seen := True;
      end Handle;

      procedure Start is
      begin
         Flags := Bit;
         Compare := Test_Interrupt.Count + 50;
         Mask := Mask or Bit;
      end Start;

   end Handler;

   procedure Trigger is
   begin
      Handler.Start;
   end Trigger;

end Test_Interrupt;
