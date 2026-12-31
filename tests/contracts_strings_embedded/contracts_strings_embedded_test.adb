with Ada.Calendar;                    use Ada.Calendar;
with Ada.Characters.Conversions;      use Ada.Characters.Conversions;
with Ada.Strings;                     use Ada.Strings;
with Ada.Strings.Equal_Case_Insensitive;
with Ada.Strings.Fixed;
with Ada.Strings.Less_Case_Insensitive;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;           use Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Conversions;
with Ada.Strings.UTF_Encoding;        use Ada.Strings.UTF_Encoding;
with Ada.Strings.UTF_Encoding.Strings;
with Ada.Strings.UTF_Encoding.Wide_Strings;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Strings.Wide_Fixed;
with Ada.Wide_Characters.Handling;
with Checks;                          use Checks;

procedure Contracts_Strings_Embedded_Test is

   package Narrow renames Ada.Strings.UTF_Encoding.Strings;
   package Wide   renames Ada.Strings.UTF_Encoding.Wide_Strings;
   package Long   renames Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

   --------------
   -- Calendar --
   --------------

   procedure Test_Calendar;

   procedure Test_Calendar is
      Second : constant Duration := 1.0;
      Good   : Boolean := True;
      Order  : Boolean := True;
      Y      : Year_Number;
      M      : Month_Number;
      D      : Day_Number;
      S      : Day_Duration;
      T, U   : Time;
   begin
      for Year in 1901 .. 2098 loop
         for Month in Month_Number loop
            for K in 1 .. 3 loop
               declare
                  Day  : constant Day_Number := 1 + 9 * K;
                  Part : constant Day_Duration :=
                    (case K is
                        when 1      => 0.0,
                        when 2      => 43_200.0 - Duration'Small,
                        when others => 86_400.0 - Duration'Small);
               begin
                  T := Time_Of (Year, Month, Day, Part);
                  Split (T, Y, M, D, S);
                  Good := Good and then Y = Year and then M = Month
                    and then D = Day and then S = Part;

                  U := T + Second;
                  Order := Order and then U - T = Second
                    and then U - Second = T
                    and then T < U and then T <= U and then U > T
                    and then U >= T and then T <= T and then not (T > U)
                    and then not (T < T);
               end;
            end loop;
         end loop;
      end loop;

      Check (Good, "Calendar.Time_Of and Split");
      Check (Order, "Calendar order and differences");

      begin
         T := Time_Of (2023, 2, 29);
         Check (False, "Calendar.Time_Of refuses a date");
      exception
         when Time_Error =>
            Check (True, "Calendar.Time_Of refuses a date");
      end;
   end Test_Calendar;

   -----------------------
   -- Move with an error --
   -----------------------

   procedure Test_Length_Error;

   procedure Test_Length_Error is
      Text : String (1 .. 4);
   begin
      Text := "abcd";
      Ada.Strings.Fixed.Head (Text, 6);
      Ada.Strings.Fixed.Tail (Text, 6, Right);
      Check (Text = "abcd", "Fixed.Head and Tail without an exception");

      begin
         Ada.Strings.Fixed.Head (Text, 6, Center);
         Check (False, "Fixed.Head with an exception");
      exception
         when Length_Error => Check (True, "Fixed.Head with an exception");
      end;

      begin
         Ada.Strings.Fixed.Insert (Text, 1, "x");
         Check (False, "Fixed.Insert with an exception");
      exception
         when Length_Error => Check (True, "Fixed.Insert with an exception");
      end;
   end Test_Length_Error;

   --------------------------
   -- Unbounded and others --
   --------------------------

   procedure Test_Strings;

   procedure Test_Strings is
      Text : Unbounded_String := To_Unbounded_String ("a.b.");
      Item : constant String (5 .. 7) := "a" & Character'Val (255) & "z";
   begin
      Check (Count (Text, ".") = 2
               and then Count (Text, "a.b.a") = 0
               and then Count (Text, Maps.To_Set ("ab.")) = 4,
             "Unbounded.Count");
      Replace_Slice (Text, 4, 4, "!");
      Check (Text = "a.b!", "Unbounded.Replace_Slice at the end");

      declare
         W : constant Wide_String      := To_Wide_String (Item);
         Z : constant Wide_Wide_String := To_Wide_Wide_String (W);

         Far : constant Wide_String := "a" & Wide_Character'Val (256);
      begin
         Check (W'First = 1 and then W'Last = 3
                  and then Z'First = 1 and then Z'Last = 3
                  and then To_String (Z) = Item
                  and then To_String (Far, Substitute => '?') = "a?",
                "Characters.Conversions");
      end;

      Check (Equal_Case_Insensitive ("Reset", "rESET")
               and then not Equal_Case_Insensitive ("Reset", "Rese")
               and then Less_Case_Insensitive ("ABc", "abD")
               and then Less_Case_Insensitive ("ab", "ABc")
               and then not Less_Case_Insensitive ("abc", "ABC"),
             "Case insensitive");
   end Test_Strings;

   ------------------
   -- UTF_Encoding --
   ------------------

   procedure Test_UTF;

   procedure Test_UTF is
      Codes : constant array (1 .. 10) of Wide_Wide_Character :=
        (Wide_Wide_Character'Val (16#41#),
         Wide_Wide_Character'Val (16#7F#),
         Wide_Wide_Character'Val (16#80#),
         Wide_Wide_Character'Val (16#7FF#),
         Wide_Wide_Character'Val (16#800#),
         Wide_Wide_Character'Val (16#D7FF#),
         Wide_Wide_Character'Val (16#E000#),
         Wide_Wide_Character'Val (16#FFFD#),
         Wide_Wide_Character'Val (16#1_0000#),
         Wide_Wide_Character'Val (16#10_FFFF#));
      Good : Boolean := True;
   begin
      for A of Codes loop
         for B of Codes loop
            declare
               Text  : constant Wide_Wide_String (4 .. 5) := (A, B);
               Eight : constant UTF_8_String := Long.Encode (Text);
               Mark  : constant UTF_8_String := Long.Encode (Text, True);
               Words : constant UTF_16_Wide_String := Long.Encode (Text);
               Bytes : constant UTF_String := Long.Encode (Text, UTF_16BE);
            begin
               Good := Good
                 and then Eight'First = 1 and then Eight'Last in 2 .. 8
                 and then Mark'First = 1 and then Mark'Last = Eight'Last + 3
                 and then Encoding (Mark) = UTF_8
                 and then Words'First = 1 and then Words'Last in 2 .. 4
                 and then Bytes'First = 1
                 and then Bytes'Last = 2 * Words'Last
                 and then Long.Decode (Eight) = Text
                 and then Long.Decode (Words) = Text
                 and then Long.Decode (Bytes, UTF_16BE) = Text;

               --  A Wide_Character has no value for the last two codes

               if A <= Codes (8) and then B <= Codes (8) then
                  declare
                     W : constant Wide_String := Wide.Decode (Eight);
                  begin
                     Good := Good
                       and then W'First = 1 and then W'Last = 2
                       and then Wide.Encode (W) = Eight;
                  end;
               end if;
            end;
         end loop;
      end loop;

      Check (Good, "UTF_Encoding, 4 bytes");

      Good := True;
      for Code in 0 .. 255 loop
         declare
            Text  : constant String (9 .. 10) := "a" & Character'Val (Code);
            Eight : constant UTF_8_String := Narrow.Encode (Text);
            Words : constant UTF_16_Wide_String := Narrow.Encode (Text);
         begin
            Good := Good
              and then (if Code < 128 then Eight = Text
                        else Eight'Last = 3)
              and then Eight'First = 1 and then Words'First = 1
              and then Words'Last = 2
              and then Wide_Character'Pos (Words (2)) = Code
              and then Narrow.Decode (Eight) = Text
              and then Narrow.Decode (Words) = Text;
         end;
      end loop;

      Check (Good, "UTF_Encoding of Character");

      declare
         Marks : constant UTF_String := BOM_16BE & BOM_16BE;
      begin
         Check (Narrow.Decode (Marks, UTF_16BE)'Last = 0
                  and then Wide.Decode (Marks, UTF_16BE)'Last = 0
                  and then Long.Decode (Marks, UTF_16BE)'Last = 0
                  and then Narrow.Decode (BOM_8, UTF_8)'Last = 0
                  and then Narrow.Encode ("ab", UTF_8, True)
                           = BOM_8 & "ab",
                "UTF_Encoding of marks only");
      end;

      begin
         Good := Wide.Encode (Wide_String'(1 => Wide_Character'Val (16#D800#)),
                              UTF_16LE)'Last = 0;
         Check (False, "UTF_Encoding refuses a surrogate");
      exception
         when Encoding_Error =>
            Check (Good, "UTF_Encoding refuses a surrogate");
      end;

      --  In UTF-8, with the last bytes of each: 16#D7FF#, 16#D800#, 16#DF00#,
      --  16#DF01#, 16#DFFF#, 16#E000#

      declare
         Texts : constant array (1 .. 6) of UTF_8_String (1 .. 3) :=
           (Character'Val (16#ED#) & Character'Val (16#9F#)
              & Character'Val (16#BF#),
            Character'Val (16#ED#) & Character'Val (16#A0#)
              & Character'Val (16#80#),
            Character'Val (16#ED#) & Character'Val (16#BC#)
              & Character'Val (16#80#),
            Character'Val (16#ED#) & Character'Val (16#BC#)
              & Character'Val (16#81#),
            Character'Val (16#ED#) & Character'Val (16#BF#)
              & Character'Val (16#BF#),
            Character'Val (16#EE#) & Character'Val (16#80#)
              & Character'Val (16#80#));
         Refused : Boolean;
      begin
         Good := True;
         for J in Texts'Range loop
            begin
               Refused := Ada.Strings.UTF_Encoding.Conversions.Convert
                 (Texts (J))'Last = 0;
            exception
               when Encoding_Error => Refused := True;
            end;
            Good := Good and then Refused = (J in 2 .. 5);
         end loop;
         Check (Good, "UTF_Encoding converts no surrogate");
      end;
   end Test_UTF;

   ------------------
   -- Wide strings --
   ------------------

   procedure Test_Wide;

   procedure Test_Wide is
      use Ada.Strings.Wide_Fixed;
      Text : constant Wide_String (3 .. 6) := " ab ";
      Up   : constant Wide_String :=
        Ada.Wide_Characters.Handling.To_Upper (Text);
      Good : Boolean := True;
   begin
      for N in 0 .. 6 loop
         Good := Good
           and then Head (Text, N, '.')
                    = Wide_String'(" ab ..") (1 .. N)
           and then Tail (Text, N, '.')
                    = Wide_String'(".. ab ") (7 - N .. 6)
           and then Wide_String'(N * Text)'Last = 4 * N;
      end loop;

      Check (Good
               and then Delete (Text, 4, 4)'First = 3
               and then Delete (Text, 4, 4) = " b "
               and then Insert (Text, 7, "c") = " ab c"
               and then Overwrite (Text, 6, "cd") = " abcd"
               and then Replace_Slice (Text, 4, 5, "") = "  "
               and then Trim (Text, Both) = "ab"
               and then Index (Text, "b") = 5
               and then Count (Text, " ") = 2,
             "Wide_Fixed");
      Check (Index_Non_Blank (Text) = 4
               and then Index_Non_Blank (Text, Backward) = 5
               and then Index_Non_Blank (Text, 6) = 0
               and then Index_Non_Blank (Text, 4, Backward) = 4
               and then Index (Text, "ab", 5) = 0
               and then Index (Text, "ab", 5, Backward) = 4
               and then Index (Text, "ab", 4, Backward) = 0
               and then Count (Text, "ab") = 1
               and then Insert (Text, 3, "cd") = "cd ab "
               and then Insert (Text, 5, "cd") = " acdb "
               and then Overwrite (Text, 4, "c") = " cb "
               and then Replace_Slice (Text, 1, 3, "cd") = "cdab "
               and then Replace_Slice (Text, 5, 9, "cd") = " acd"
               and then Delete (Text, 3, 6)'Last = 2
               and then Delete (Text, 5, 4) = Text,
             "Wide_Fixed, places and content");
      Check (Up'First = 3 and then Up'Last = 6 and then Up = " AB ",
             "Wide_Characters.Handling");
   end Test_Wide;

begin
   Test_Calendar;
   Test_Length_Error;
   Test_Strings;
   Test_UTF;
   Test_Wide;
   Finish;
end Contracts_Strings_Embedded_Test;
