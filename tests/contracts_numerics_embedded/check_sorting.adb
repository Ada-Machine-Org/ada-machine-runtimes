with Ada.Containers.Generic_Array_Sort;
with Ada.Containers.Generic_Constrained_Array_Sort;
with Parts; use Parts;

procedure Check_Sorting is

   --  The order is weak: elements with the same key are different. The tags
   --  show that the result is a permutation.

   type Element is record
      Key, Tag : Integer;
   end record;

   function "<" (Left, Right : Element) return Boolean is
     (Left.Key < Right.Key);

   type Vector is array (Integer range <>) of Element;
   procedure Sort is
     new Ada.Containers.Generic_Array_Sort (Integer, Element, Vector);

   subtype Letter is Character range 'a' .. 'e';
   type Table is array (Letter) of Element;
   procedure Sort is new Ada.Containers.Generic_Constrained_Array_Sort
     (Letter, Element, Table);

   function Is_Sorted (X, Old : Vector) return Boolean;
   --  The postcondition, and that each element is there as often as before

   function Is_Sorted (X, Old : Vector) return Boolean is
      Seen : array (1 .. X'Length) of Boolean := (others => False);
   begin
      for J in X'Range loop
         if (J > X'First and then X (J) < X (J - 1))
           or else X (J).Tag not in Seen'Range
           or else Seen (X (J).Tag)
           or else X (J) /= Old (Old'First + (X (J).Tag - 1))
         then
            return False;
         end if;
         Seen (X (J).Tag) := True;
      end loop;
      return X'First = Old'First and then X'Last = Old'Last;
   end Is_Sorted;

   Good : Boolean;
   Seed : Natural := 1;

begin
   --  All arrays of up to six elements, with as many keys

   for Length in 0 .. 6 loop
      Good := True;
      for Number in 0 .. Length ** Length - 1 loop
         declare
            X    : Vector (-2 .. Length - 3);
            Old  : Vector (X'Range);
            Rest : Natural := Number;
         begin
            for J in X'Range loop
               X (J) := (Key => Rest mod Length, Tag => J + 3);
               Rest  := Rest / Length;
            end loop;
            Old := X;
            Sort (X);
            Good := Good and then Is_Sorted (X, Old);
         end;
      end loop;
      Check (Good, "Generic_Array_Sort, length" & Length'Image);
   end loop;

   Good := True;
   for Length in 7 .. 100 loop
      declare
         X   : Vector (1 .. Length);
         Old : Vector (X'Range);
      begin
         for J in X'Range loop
            Seed  := (Seed * 5 + 3) mod 65_536;
            X (J) := (Key => Seed / 1024 - 32, Tag => J);
         end loop;
         Old := X;
         Sort (X);
         Good := Good and then Is_Sorted (X, Old);
      end;
   end loop;
   Check (Good, "Generic_Array_Sort, up to 100");

   --  At both ends of the index type

   declare
      Low  : Vector (Integer'First .. Integer'First + 4) :=
        ((5, 1), (4, 2), (4, 3), (1, 4), (3, 5));
      High : Vector (Integer'Last - 4 .. Integer'Last) := Low;
      None : Vector (Integer'Last .. Integer'First);
      Old  : constant Vector := Low;
   begin
      Sort (Low);
      Sort (High);
      Sort (None);
      Check (Is_Sorted (Low, Old), "Generic_Array_Sort at Integer'First");
      Check (High = Low, "Generic_Array_Sort at Integer'Last");
   end;

   Good := True;
   for Number in 0 .. 5 ** 5 - 1 loop
      declare
         X    : Table;
         A, B : Vector (1 .. 5);
         Rest : Natural := Number;
      begin
         for C in Letter loop
            X (C) := (Key => Rest mod 5, Tag => Letter'Pos (C) - 96);
            A (Letter'Pos (C) - 96) := X (C);
            Rest := Rest / 5;
         end loop;
         Sort (X);
         for C in Letter loop
            B (Letter'Pos (C) - 96) := X (C);
         end loop;
         Good := Good and then Is_Sorted (B, A);
      end;
   end loop;
   Check (Good, "Generic_Constrained_Array_Sort");
end Check_Sorting;
