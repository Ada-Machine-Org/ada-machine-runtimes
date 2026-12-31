with AVR_Device;
with Interfaces; use Interfaces;
with Signal;
with Tiny_Data;  use Tiny_Data;

procedure Tiny_Test is

   --  Values the compiler cannot compute in advance

   function Hide (X : Integer) return Integer;
   function Hide_32 (X : Integer_32) return Integer_32;

   function Hide (X : Integer) return Integer is
      Copy : Integer with Volatile;
   begin
      Copy := X;
      return Copy;
   end Hide;

   function Hide_32 (X : Integer_32) return Integer_32 is
      Copy : Integer_32 with Volatile;
   begin
      Copy := X;
      return Copy;
   end Hide_32;

   function Multiply (X, Y : Integer) return Integer;
   --  Without the check that the result is an Integer

   function Multiply (X, Y : Integer) return Integer is
      pragma Suppress (Overflow_Check);
   begin
      return X * Y;
   end Multiply;

   procedure Check (Good : Boolean; Bit : Unsigned_16) with No_Inline;

   procedure Check (Good : Boolean; Bit : Unsigned_16) is
   begin
      if not Good then
         Result := Result or Bit;
      end if;
   end Check;

   Has_16_Registers : constant Boolean := AVR_Device.RAM_Start = 16#40#;
   --  ATtiny4 to 40, 102 and 104: no 32-bit multiplication, and no check of a
   --  16-bit one, which "mod" has too (rts_llvm_builtins/avr/integer/mulsi3.S)

begin
   Signal.Started;
   pragma Warnings (Off, "condition is always*");

   Check (Initialized = 16#1234#, 1);
   Check (Zero = 0, 2);
   Zero := Zero + 1;
   Check (Zero = 1, 4);

   --  Some chips have only 512 bytes for the program

   if AVR_Device.Flash_Size >= 1024 then
      Check (Hide (-1700) / Hide (17) = -100, 8);
      Check (Multiply (Hide (-123), Hide (45)) = -5535, 16);
   end if;

   if AVR_Device.Flash_Size >= 2048 and then not Has_16_Registers then
      Check (Hide (-17) mod 5 = 3, 32);
      Check (Hide (-123) * Hide (45) = -5535, 64);
      Check (Hide_32 (100_007) * Hide_32 (13) = 1_300_091, 128);
   end if;

   if AVR_Device.Flash_Size >= (if Has_16_Registers then 4096 else 2048) then
      Check (Hide_32 (1_000_007) / Hide_32 (13) = 76_923, 256);
   end if;

   Result := Result or 16#8000#;
   Signal.Finished (if Result = 16#8000# then 0 else 1);
end Tiny_Test;
