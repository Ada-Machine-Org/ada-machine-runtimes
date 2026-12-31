with Ada.Streams;  use Ada.Streams;
with Parts;        use Parts;
with GNAT.CRC32;   use GNAT.CRC32;
with GNAT.MD5;
with GNAT.SHA1;
with GNAT.SHA256;
with GNAT.SHA512;
with Interfaces;   use Interfaces;

procedure Check_Checksums is

   Text  : constant String := "123456789";
   Bytes : constant Stream_Element_Array (0 .. 8) :=
     (16#31#, 16#32#, 16#33#, 16#34#, 16#35#, 16#36#, 16#37#, 16#38#, 16#39#);

   function Bit_By_Bit (Start : Unsigned_32; C : Character)
     return Unsigned_32;
   --  The remainder without a table

   function Bit_By_Bit (Start : Unsigned_32; C : Character)
     return Unsigned_32
   is
      X : Unsigned_32 := Start xor Character'Pos (C);
   begin
      for K in 1 .. 8 loop
         X := (if (X and 1) = 1 then Shift_Right (X, 1) xor 16#EDB8_8320#
               else Shift_Right (X, 1));
      end loop;
      return X;
   end Bit_By_Bit;

   function Is_Hexadecimal (S : String) return Boolean is
     (for all C of S => C in '0' .. '9' | 'a' .. 'f');

   A, B : CRC32;
   Good : Boolean := True;
   Old  : Unsigned_32 := 16#1234_5678#;

begin
   Initialize (A);
   Check (Get_Value (A) = 0, "CRC32 of nothing");
   Update (A, Text (1 .. 0));
   Check (Get_Value (A) = 0, "CRC32 of an empty string");
   Update (A, Text);
   Check (Get_Value (A) = 16#CBF4_3926#, "CRC32 of a string");

   Initialize (B);
   Update (B, Bytes (0 .. 3));
   Update (B, Bytes (4 .. 8));
   Check (Get_Value (B) = Get_Value (A), "CRC32 of two parts");

   for C in Character loop
      Old  := Old * 69_069 + 1;
      A    := CRC32 (Old);
      Update (A, C);
      Good := Good and then Unsigned_32 (A) = Bit_By_Bit (Old, C);
   end loop;
   Check (Good, "CRC32 of each character");

   Good := True;
   for Length in 0 .. 130 loop
      declare
         S : constant String (1 .. Length) := (others => 'x');
      begin
         Good := Good
           and then Is_Hexadecimal (GNAT.MD5.Digest (S))
           and then Is_Hexadecimal (GNAT.SHA1.Digest (S))
           and then Is_Hexadecimal (GNAT.SHA256.Digest (S))
           and then Is_Hexadecimal (GNAT.SHA512.Digest (S));
      end;
   end loop;
   Check (Good, "Digests are hexadecimal");
   Check
     (GNAT.SHA256.Digest ("abc") =
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
      "SHA256 of abc");
end Check_Checksums;
