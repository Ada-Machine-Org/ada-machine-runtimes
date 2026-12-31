with Checks;                  use Checks;
pragma Warnings (Off, "*internal GNAT unit");
pragma Warnings (Off, "*non-portable*");
with System.Bit_Ops;          use System.Bit_Ops;
pragma Warnings (On, "*non-portable*");
pragma Warnings (On, "*internal GNAT unit");
with System.Storage_Elements; use System.Storage_Elements;

--  The compiler calls these subprograms for "and", "or", "xor" and "not"

procedure Bit_Arrays_Test is

   type Bits is array (Positive range <>) of Boolean with Pack;

   A : Bits (1 .. 32_761) := (others => False) with Volatile;
   B : Bits (1 .. 32_761) := (others => False) with Volatile;
   --  4096 bytes each

   function All_Are (Value : Storage_Element) return Boolean;
   function All_Are (Value : Storage_Element) return Boolean is
      Bytes : Storage_Array (1 .. 4096) with Import, Address => A'Address;
   begin
      return (for all X of Bytes => X = Value);
   end All_Are;

   Length : Natural := A'Length with Volatile, Export;

begin
   Bit_Not (A'Address, Length, A'Address);
   Check (All_Are (16#FF#), "not");
   Bit_Xor (A'Address, Length, B'Address, Length, A'Address);
   Check (All_Are (16#FF#), "xor");
   Bit_And (A'Address, Length, B'Address, Length, A'Address);
   Check (All_Are (0), "and");
   Bit_Not (B'Address, Length, B'Address);
   Bit_Or (A'Address, Length, B'Address, Length, A'Address);
   Check (All_Are (16#FF#), "or");
   Check (Bit_Eq (A'Address, Length, B'Address, Length), "=");
   Finish;
end Bit_Arrays_Test;
