with Ada.Strings;         use Ada.Strings;
with Ada.Strings.Bounded;
with Ada.Strings.Fixed;   use Ada.Strings.Fixed;
with Ada.Strings.Maps;    use Ada.Strings.Maps;
with Checks;              use Checks;

procedure Contracts_Strings_Test is

   Letters : constant String (1 .. 3) := " ab";

   procedure Fill (Text : out String; Number : Natural);
   --  Each text of this length has a number from 0 on

   procedure Fill (Text : out String; Number : Natural) is
      Rest : Natural := Number;
   begin
      for C of Text loop
         C := Letters (Rest mod 3 + 1);
         Rest := Rest / 3;
      end loop;
   end Fill;

   ----------
   -- Move --
   ----------

   function Fits
     (Source  : String;
      Length  : Natural;
      Justify : Alignment) return Boolean;
   --  No character other than a space is lost

   function Fits
     (Source  : String;
      Length  : Natural;
      Justify : Alignment) return Boolean
   is
   begin
      if Source'Length <= Length then
         return True;
      elsif Justify = Center then
         return False;
      end if;

      for J in 1 .. Source'Length - Length loop
         if (if Justify = Left
             then Source (Source'Last - (J - 1))
             else Source (Source'First + (J - 1))) /= ' '
         then
            return False;
         end if;
      end loop;

      return True;
   end Fits;

   function Moved
     (Source, Target : String;
      Drop           : Truncation;
      Justify        : Alignment) return Boolean;
   --  Target is what the postcondition says

   function Moved
     (Source, Target : String;
      Drop           : Truncation;
      Justify        : Alignment) return Boolean
   is
      Extra : constant Integer := Target'Length - Source'Length;
      Shift : Integer;
      K     : Integer;
   begin
      if Extra >= 0 then
         Shift := (case Justify is
                      when Left   => 0,
                      when Right  => Extra,
                      when Center => Extra / 2);
      elsif Drop = Left or else (Drop = Error and then Justify = Right) then
         Shift := Extra;
      else
         Shift := 0;
      end if;

      for J in Target'Range loop
         K := J - Target'First - Shift;
         if Target (J) /= (if K in 0 .. Source'Length - 1
                           then Source (Source'First + K)
                           else ' ')
         then
            return False;
         end if;
      end loop;

      return True;
   end Moved;

   procedure Test_Move (First : Positive; Name : String);

   procedure Test_Move (First : Positive; Name : String) is
      Target : String (First .. First + 4);
      Good   : Boolean := True;
   begin
      for Length in 0 .. 4 loop
         declare
            Source : String (First .. First + (Length - 1));
         begin
            for Number in 0 .. 3 ** Length - 1 loop
               Fill (Source, Number);
               for Size in 1 .. 5 loop
                  for Drop in Truncation loop
                     for Justify in Alignment loop
                        if Drop /= Error
                          or else Fits (Source, Size, Justify)
                        then
                           Move (Source, Target (First .. First + (Size - 1)),
                                 Drop, Justify);
                           Good := Good
                             and then
                               Moved (Source,
                                      Target (First .. First + (Size - 1)),
                                      Drop, Justify);
                        end if;
                     end loop;
                  end loop;
               end loop;
            end loop;
         end;
      end loop;

      Check (Good, Name);
   end Test_Move;

   -----------
   -- Count --
   -----------

   package Names is new Ada.Strings.Bounded.Generic_Bounded_Length (4);

   procedure Test_Count (First : Positive; Name : String);

   procedure Test_Count (First : Positive; Name : String) is
      Good : Boolean := True;
      N    : Natural;
      Any  : Boolean;
   begin
      for Length in 0 .. 4 loop
         declare
            Source : String (First .. First + (Length - 1));
         begin
            for Number in 0 .. 3 ** Length - 1 loop
               Fill (Source, Number);
               for Size in 1 .. 2 loop
                  declare
                     Pattern : constant String := Letters (2 .. Size + 1);
                  begin
                     N := Count (Source, Pattern);
                     Any := False;
                     for J in 0 .. Length - Size loop
                        Any := Any
                          or else
                            Source (First + J .. First + J + (Size - 1))
                              = Pattern;
                     end loop;
                     Good := Good and then N <= Length / Size
                       and then (N = 0) = not Any
                       and then
                         Names.Count (Names.To_Bounded_String (Source),
                                      Pattern) = N;
                  end;
               end loop;

               N := Count (Source, To_Set ('a'));
               Good := Good and then N <= Length
                 and then (N = 0) = (for all C of Source => C /= 'a')
                 and then (N = Length) = (for all C of Source => C = 'a');
            end loop;
         end;
      end loop;

      Check (Good, Name);
   end Test_Count;

   ----------------------------------
   -- Head, Tail, Delete and others --
   ----------------------------------

   procedure Test_Procedures;

   procedure Test_Procedures is
      Text, Copy : String (1 .. 4);
      Good       : Boolean := True;
   begin
      for Number in 0 .. 3 ** 4 - 1 loop
         Fill (Copy, Number);
         for J in Copy'Range loop
            Text := Copy;
            Head (Text, J);
            Good := Good
              and then Moved (Head (Copy, J), Text, Error, Left);

            Text := Copy;
            Tail (Text, J, Right);
            Good := Good
              and then Moved (Tail (Copy, J), Text, Error, Right);

            Text := Copy;
            Delete (Text, J, 3);
            Good := Good
              and then Moved (Delete (Copy, J, 3), Text, Error, Left);

            Text := Copy;
            Insert (Text, J, "xy", Drop => Left);
            Good := Good
              and then Moved (Insert (Copy, J, "xy"), Text, Left, Left);

            Text := Copy;
            Overwrite (Text, J, "xy");
            Good := Good
              and then Moved (Overwrite (Copy, J, "xy"), Text, Right, Left);

            Text := Copy;
            Replace_Slice (Text, J, 4, "xy", Drop => Right);
            Good := Good
              and then
                Moved (Replace_Slice (Copy, J, 4, "xy"), Text, Right, Left);
         end loop;

         Text := Copy;
         Trim (Text, Both, Right);
         Good := Good and then Moved (Trim (Copy, Both), Text, Error, Right);
      end loop;

      Check (Good, "Fixed procedures");
   end Test_Procedures;

   ----------
   -- Maps --
   ----------

   procedure Test_Maps;

   procedure Test_Maps is
      Set     : Character_Set;
      Good    : Boolean := True;
      Corners : constant String (1 .. 6) :=
        (Character'Val (0), Character'Val (1), 'a', 'c',
         Character'Val (254), Character'Val (255));
   begin
      --  The last round has every second character, so 128 ranges. An AVR
      --  may be too small for the last two rounds.

      for Number in 0 .. (if Integer'Size = 16 then 63 else 65) loop
         Set := Null_Set;
         for J in Corners'Range loop
            if (Number / 2 ** (J - 1)) mod 2 = 1 then
               Set := Set or To_Set (Corners (J));
            end if;
         end loop;

         if Number = 64 then
            Set := not Null_Set;
         elsif Number = 65 then
            for J in 0 .. 127 loop
               Set := Set or To_Set (Character'Val (2 * J));
            end loop;
         end if;

         declare
            Ranges : constant Character_Ranges   := To_Ranges (Set);
            All_Of : constant Character_Sequence := To_Sequence (Set);
         begin
            Good := Good and then Ranges'First = 1
              and then Ranges'Last in 0 .. 128
              and then All_Of'First = 1
              and then All_Of'Last in 0 .. 256;
            for J in Ranges'Range loop
               Good := Good and then Ranges (J).Low <= Ranges (J).High
                 and then
                   (J = 1
                      or else Character'Pos (Ranges (J - 1).High) + 1
                                < Character'Pos (Ranges (J).Low));
            end loop;
         end;
      end loop;

      Check (Good, "Maps.To_Ranges");
      Check (To_Domain (Identity)'Last = 0
               and then To_Range (Identity)'Last = 0
               and then To_Domain (To_Mapping ("ab", "ba"))'Last = 2
               and then To_Range (To_Mapping ("ab", "ba")) = "ba",
             "Maps.To_Domain");
   end Test_Maps;

begin
   Test_Move (1, "Fixed.Move");
   Test_Move (Integer'Last - 4, "Fixed.Move at the last index");
   Test_Count (1, "Fixed.Count");
   Test_Count (Integer'Last - 4, "Fixed.Count at the last index");
   Test_Procedures;
   Test_Maps;
   Finish;
end Contracts_Strings_Test;
