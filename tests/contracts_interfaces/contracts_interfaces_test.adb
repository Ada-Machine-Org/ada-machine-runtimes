--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Checks;                  use Checks;
with Interfaces;              use Interfaces;
with Interfaces.C;            use Interfaces.C;
with Interfaces.C.Strings;    use Interfaces.C.Strings;
with Shift_Checks;
with System;                  use System;
with System.Address_To_Access_Conversions;
pragma Warnings (Off, "*internal GNAT unit");
pragma Warnings (Off, "*non-portable*");
with System.Byte_Swapping;    use System.Byte_Swapping;
pragma Warnings (On, "*non-portable*");
pragma Warnings (On, "*internal GNAT unit");
with System.Storage_Elements; use System.Storage_Elements;

procedure Contracts_Interfaces_Test is

   package Shifts_8  is new Shift_Checks (Unsigned_8);
   package Shifts_16 is new Shift_Checks (Unsigned_16);
   package Shifts_32 is new Shift_Checks (Unsigned_32);
   package Shifts_64 is new Shift_Checks (Unsigned_64);

   procedure Test_Swaps;
   procedure Test_Addresses;
   procedure Test_Strings;
   procedure Test_Conversions;

   ----------------
   -- Test_Swaps --
   ----------------

   procedure Test_Swaps is
      Good_16, Good_32, Good_64 : Boolean := True;

      function Reversed (X : Unsigned_64; Bytes : Positive) return Unsigned_64;
      --  By division and multiplication

      function Reversed (X : Unsigned_64; Bytes : Positive) return Unsigned_64
      is
         Rest : Unsigned_64 := X;
         R    : Unsigned_64 := 0;
      begin
         for J in 1 .. Bytes loop
            R := R * 256 + Rest mod 256;
            Rest := Rest / 256;
         end loop;
         return R;
      end Reversed;

      X : Unsigned_64 := 1;
   begin
      for J in 1 .. 300 loop
         Good_16 := Good_16 and
           Unsigned_64 (Bswap_16 (Unsigned_16 (X mod 2 ** 16))) =
             Reversed (X mod 2 ** 16, 2);
         Good_32 := Good_32 and
           Unsigned_64 (Bswap_32 (Unsigned_32 (X mod 2 ** 32))) =
             Reversed (X mod 2 ** 32, 4);
         Good_64 := Good_64 and Bswap_64 (X) = Reversed (X, 8);

         --  Each bit alone, then numbers without order

         X := (if J < 64 then X * 2 else X * 6_364_136_223_846_793_005 + 77);
      end loop;
      Check (Good_16, "Bswap_16");
      Check (Good_32, "Bswap_32");
      Check (Good_64, "Bswap_64");
   end Test_Swaps;

   --------------------
   -- Test_Addresses --
   --------------------

   procedure Test_Addresses is

      Last : constant Integer_Address := Integer_Address'Last;
      Half : constant Integer_Address := Last / 2 + 1;

      A : array (1 .. 12) of Integer_Address :=
        (0, 1, 2, 7, 100, Half - 100, Half - 1, Half, Half + 1, Last - 100,
         Last - 1, Last) with Volatile;

      N : array (1 .. 11) of Storage_Offset :=
        (Storage_Offset'First, -1_000, -4, -3, -1, 0, 1, 3, 4, 1_000,
         Storage_Offset'Last) with Volatile;

      package Conversions is new System.Address_To_Access_Conversions
        (Integer);
      use type Conversions.Object_Pointer;

      function Distance (X, Y : Integer_Address) return Storage_Offset;

      function Distance (X, Y : Integer_Address) return Storage_Offset is
         pragma Suppress (Overflow_Check);
      begin
         return To_Address (X) - To_Address (Y);
      end Distance;

      Sum, Difference, Wrapped, Order, Rest, Null_Pointer : Boolean := True;
   begin
      for X of A loop
         for D of N loop
            Sum := Sum
              and To_Integer (To_Address (X) + D) = X + Integer_Address'Mod (D)
              and To_Integer (D + To_Address (X)) = X + Integer_Address'Mod (D)
              and To_Integer (To_Address (X) - D) =
                    X - Integer_Address'Mod (D);

            --  As mod of a natural number. A negative divisor is an error,
            --  which GNATprove does not find.

            if D > 0 then
               Rest := Rest
                 and To_Address (X) mod D =
                       Storage_Offset (X mod Integer_Address (D));
            end if;
         end loop;
         for Y of A loop
            Order := Order
              and ((To_Address (X) < To_Address (Y)) = (X < Y))
              and ((To_Address (X) = To_Address (Y)) = (X = Y));

            --  The distance has a sign. It overflows between the two halves
            --  of the address space, which GNATprove does not find.

            Wrapped := Wrapped
              and Integer_Address'Mod (Distance (X, Y)) = X - Y;
            if X >= Y and then (X < Half or Y >= Half) then
               Difference := Difference
                 and To_Address (X) - To_Address (Y) = Storage_Offset (X - Y)
                 and To_Address (Y) - To_Address (X) = -Storage_Offset (X - Y);
            end if;
         end loop;
         Null_Pointer := Null_Pointer
           and ((Conversions.To_Pointer (To_Address (X)) = null) = (X = 0));
      end loop;
      Check (Sum, "address and offset");
      Check (Rest, "address mod number");
      Check (Order, "order of addresses");
      Check (Difference, "distance of addresses, with its sign");
      Check (Wrapped, "distance of addresses without overflow checks");
      Check (Null_Pointer, "To_Pointer: null for Null_Address only");
      Check (To_Integer (Null_Address) = 0, "Null_Address");
   end Test_Addresses;

   Letters : constant array (0 .. 2) of Character :=
     (ASCII.NUL, 'a', Character'Val (255));

   ------------------
   -- Test_Strings --
   ------------------

   procedure Test_Strings is

      Memory : aliased char_array := (0 .. 5 => nul);
      P      : constant chars_ptr := To_Chars_Ptr (Memory'Unchecked_Access);

      function Prefix (S : String) return String;
      --  Up to the first NUL

      procedure Look (S : String; P : chars_ptr; Good : in out Boolean);
      --  P is a copy of S

      procedure Fill (S : String);
      --  Memory becomes S and a nul

      function Prefix (S : String) return String is
      begin
         for J in S'Range loop
            if S (J) = ASCII.NUL then
               return S (S'First .. J - 1);
            end if;
         end loop;
         return S;
      end Prefix;

      procedure Look (S : String; P : chars_ptr; Good : in out Boolean) is
         X : constant String := Prefix (S);
         V : constant String := Value (P);
         C : constant char_array := Value (P);
      begin
         Good := Good and P /= Null_Ptr and Strlen (P) = X'Length
           and V = X and V'First = 1
           and C'First = 0 and C'Last = X'Length and C (C'Last) = nul;
         for J in X'Range loop
            Good := Good
              and Character (C (size_t (J - X'First))) = X (J);
         end loop;
         for L in 1 .. 5 loop
            declare
               V : constant String := Value (P, size_t (L));
               C : constant char_array := Value (P, size_t (L));
               N : constant Natural := Natural'Min (L, X'Length);
            begin
               Good := Good and V = X (X'First .. X'First + (N - 1))
                 and V'First = 1 and C'First = 0
                 and C'Last = size_t (Natural'Min (L - 1, X'Length));
               for J in C'Range loop
                  Good := Good and Character (C (J)) =
                    (if J < X'Length then X (X'First + Natural (J))
                     else ASCII.NUL);
               end loop;
            end;
         end loop;
      end Look;

      procedure Fill (S : String) is
      begin
         Memory := (others => nul);
         for J in S'Range loop
            Memory (size_t (J - S'First)) := char (S (J));
         end loop;
      end Fill;

      Values, News, Updates : Boolean := True;
      Text : String (3 .. 6);
      Part : String (5 .. 6);
      Rest : Natural;
      Old  : chars_ptr;
   begin
      for Code in 0 .. 80 loop
         Rest := Code;
         for C of Text loop
            C := Letters (Rest mod 3);
            Rest := Rest / 3;
         end loop;
         for Length in 0 .. 4 loop
            declare
               S : String renames Text (3 .. 2 + Length);
            begin
               if Length = 4 or Text (6) = ASCII.NUL then
                  Fill (S);
                  Look (S, P, Values);
               end if;
            end;
         end loop;

         --  Each part of one or two characters at each place that is allowed

         for Code in 0 .. 8 loop
            Part := (Letters (Code mod 3), Letters (Code / 3));
            for Length in 1 .. 2 loop
               for Offset in 0 .. Prefix (Text)'Length - Length loop
                  declare
                     S : String := Text;
                     U : String renames Part (5 .. 4 + Length);
                     C : char_array (7 .. 6 + size_t (Length));
                  begin
                     S (3 + Offset .. 2 + Offset + Length) := U;
                     Fill (Text);
                     Update (P, size_t (Offset), U);
                     Look (S, P, Updates);
                     for J in U'Range loop
                        C (size_t (J + 2)) := char (U (J));
                     end loop;
                     Fill (Text);
                     Update (P, size_t (Offset), C, Check => False);
                     Look (S, P, Updates);
                  end;
               end loop;
            end loop;
         end loop;
      end loop;
      Check (Values, "Strlen and Value");
      Check (Updates, "Update");

      --  Not many, as light does not free memory

      Old := New_String ("");
      Look ("", Old, News);
      for Code in 0 .. 26 loop
         Text (3 .. 5) := (Letters (Code / 9), Letters (Code / 3 mod 3),
                           Letters (Code mod 3));
         declare
            C : char_array (1 .. 3);
            Q : chars_ptr;
         begin
            for J in C'Range loop
               C (J) := char (Text (2 + Natural (J)));
            end loop;
            Q := New_Char_Array (C);
            Look (Text (3 .. 5), Q, News);
            Q := New_String (Text (3 .. 5));
            News := News and Q /= Old;
            Look (Text (3 .. 5), Q, News);
         end;
      end loop;
      Look ("", Old, News);
      Check (News, "New_String and New_Char_Array");
   end Test_Strings;

   ----------------------
   -- Test_Conversions --
   ----------------------

   procedure Test_Conversions is
      Good_C, Good_Ada, Good_Empty : Boolean := True;
      Text   : String (3 .. 5);
      Target : char_array (4 .. 8);
      Copy   : String (2 .. 6);
      Count  : size_t;
      Number : Natural;
   begin
      for Code in 0 .. 26 loop
         Text := (Letters (Code / 9), Letters (Code / 3 mod 3),
                  Letters (Code mod 3));
         for Append in Boolean loop
            for Length in (if Append then 0 else 1) .. 3 loop
               declare
                  S : String renames Text (3 .. 2 + Length);
                  C : constant char_array := To_C (S, Append);
                  L : constant size_t :=
                    size_t (Length + Boolean'Pos (Append));
                  First_Nul : Natural := Length;
               begin
                  To_C (S, Target, Count, Append);
                  Good_C := Good_C and C'First = 0 and C'Last = L - 1
                    and Count = L and Target (4 .. 3 + L) = C
                    and (if Append then C (C'Last) = nul);
                  for J in S'Range loop
                     Good_C := Good_C
                       and Character (C (size_t (J - S'First))) = S (J);
                  end loop;
                  for J in reverse S'Range loop
                     if S (J) = ASCII.NUL then
                        First_Nul := J - S'First;
                     end if;
                  end loop;
                  Good_C := Good_C
                    and (Is_Nul_Terminated (C) =
                           (Append or First_Nul < Length));
                  if Append then
                     To_Ada (Target (4 .. 3 + L), Copy, Number);
                     Good_Ada := Good_Ada
                       and To_Ada (C) = S (3 .. 2 + First_Nul)
                       and To_Ada (C)'First = 1
                       and Number = First_Nul
                       and Copy (2 .. 1 + Number) = S (3 .. 2 + First_Nul);
                  end if;
                  To_Ada (Target (4 .. 3 + L), Copy, Number, False);
                  Good_Ada := Good_Ada
                    and To_Ada (C, False)'Length = L
                    and To_Ada (C, False) (1 .. Length) = S
                    and Number = Natural (L)
                    and Copy (2 .. 1 + Length) = S;
               end;
            end loop;
         end loop;
      end loop;

      --  The preconditions allow an array without elements

      To_Ada (Target (5 .. 4), Copy, Number, Trim_Nul => False);
      Good_Empty := Number = 0
        and To_Ada (Target (5 .. 4), Trim_Nul => False) = "";
      Check (Good_C, "To_C");
      Check (Good_Ada, "To_Ada");
      Check (Good_Empty, "To_Ada of no elements");
   end Test_Conversions;

begin
   Shifts_8.Run ("8");
   Shifts_16.Run ("16");
   Shifts_32.Run ("32");
   Shifts_64.Run ("64");
   Test_Swaps;
   Test_Addresses;
   Test_Strings;
   Test_Conversions;
   Finish;
end Contracts_Interfaces_Test;
