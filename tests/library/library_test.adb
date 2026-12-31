with Ada.Containers.Vectors;
with Ada.Storage_IO;
with Ada.Strings.Unbounded;           use Ada.Strings.Unbounded;
with Ada.Strings.Wide_Unbounded;
with Ada.Strings.Wide_Wide_Unbounded;
with Checks;                          use Checks;
with Interfaces.COBOL;                use Interfaces.COBOL;
with Interfaces.Packed_Decimal;       use Interfaces.Packed_Decimal;
with System.Storage_Elements;         use System.Storage_Elements;
with Variants;                        use Variants;

procedure Library_Test is

   -------------
   -- Storage --
   -------------

   subtype Index is Integer range 0 .. 12;
   type Message (Length : Index := 12) is record
      Text : String (1 .. Length);
   end record;

   type Guarded is record
      Item  : Message (4);
      Guard : String (1 .. 8);
   end record;

   type Small is range -100_000 .. 100_000;      --  18 bits

   package Message_IO is new Ada.Storage_IO (Message);
   package Small_IO   is new Ada.Storage_IO (Small);
   package String_IO  is new Ada.Storage_IO (Unbounded_String);

   type Named (Length : Index := 12) is record
      Name : Unbounded_String;
      Text : String (1 .. Length);
   end record;
   package Named_IO is new Ada.Storage_IO (Named);

   --  There is no default value for this one
   type Pointing (Length : Index := 12) is record
      Target : not null access constant String;
      Text   : String (1 .. Length);
   end record;
   package Pointing_IO is new Ada.Storage_IO (Pointing);

   procedure Clear (M : in out Message);
   procedure Clear (M : in out Message) is
   begin
      M := (9, "         ");
   end Clear;
   pragma No_Inline (Clear);

   function Length (M : Message) return Index;
   function Length (M : Message) return Index is (M.Length);
   pragma No_Inline (Length);

   procedure Storage;
   procedure Storage is
      Buffer : Message_IO.Buffer_Type;
      G      : Guarded := (Item => (4, "abcd"), Guard => "????????");
      M      : Message := (4, "efgh");
      Number : Small_IO.Buffer_Type;
      S      : Small;
   begin
      Message_IO.Write (Buffer, G.Item);
      G.Item.Text := "    ";
      G.Guard := "!!!!!!!!";
      Message_IO.Read (Buffer, G.Item);
      Check (G.Item.Text = "abcd", "Storage_IO constrained record");
      Check (G.Guard = "!!!!!!!!", "Storage_IO memory behind it");

      Message_IO.Write (Buffer, M);
      Clear (M);
      Message_IO.Read (Buffer, M);
      Check (M = (4, "efgh"), "Storage_IO unconstrained record");

      Message_IO.Write (Buffer, (9, "123456789"));
      begin
         Message_IO.Read (Buffer, G.Item);
         Check (False, "Storage_IO other discriminant");
      exception
         when Constraint_Error =>
            Check (Length (G.Item) = 4, "Storage_IO other discriminant");
      end;

      Small_IO.Write (Number, -1);
      Small_IO.Read (Number, S);
      Check (S = -1, "Storage_IO -1 in 18 bits");
      Small_IO.Write (Number, Small'First);
      Small_IO.Read (Number, S);
      Check (S = Small'First, "Storage_IO first of 18 bits");
   end Storage;

   --  A controlled type is neither copied nor finalized on the way

   Hello : aliased constant String := "hello";
   Guard : aliased constant String := "";

   procedure Clear (P : in out Pointing);
   procedure Clear (P : in out Pointing) is
   begin
      P := (P.Length, Guard'Access, (others => ' '));
   end Clear;
   pragma No_Inline (Clear);

   procedure Storage_Access;
   procedure Storage_Access is
      Buffer : Pointing_IO.Buffer_Type;
      P      : Pointing (4) := (4, Hello'Access, "abcd");
   begin
      Pointing_IO.Write (Buffer, P);
      Clear (P);
      Pointing_IO.Read (Buffer, P);
      Check (P = (4, Hello'Access, "abcd"),
             "Storage_IO record without a default value");
   end Storage_Access;

   procedure Storage_Controlled;
   procedure Storage_Controlled is
      Buffer : String_IO.Buffer_Type;
      Text   : Unbounded_String := To_Unbounded_String (String'(1 .. 300 => 'x'));
      Other  : Named_IO.Buffer_Type;
      Short  : Named (4) := (4, Text, "abcd");
   begin
      for I in 1 .. 200 loop
         String_IO.Write (Buffer, Text);
         String_IO.Read (Buffer, Text);
      end loop;
      Check (To_String (Text) = (1 .. 300 => 'x'),
             "Storage_IO controlled type");
      for I in 1 .. 200 loop
         Named_IO.Write (Other, Short);
         Named_IO.Read (Other, Short);
      end loop;
      Check (Short = (4, Text, "abcd"),
             "Storage_IO constrained record with a controlled component");
   end Storage_Controlled;

   ------------------
   -- Wide_Strings --
   ------------------

   procedure Wide_Strings;
   procedure Wide_Strings is
      use Ada.Strings.Wide_Unbounded;
      use Ada.Strings.Wide_Wide_Unbounded;
      W  : Unbounded_Wide_String;
      WW : Unbounded_Wide_Wide_String;
   begin
      --  More than the heap has, if the old text is not freed

      for I in 1 .. 6_000 loop
         Set_Unbounded_Wide_String (W, (1 .. 100 => 'w'));
         Set_Unbounded_Wide_Wide_String (WW, (1 .. 100 => 'z'));
      end loop;
      Check (To_Wide_String (W) = (1 .. 100 => 'w'),
             "Set_Unbounded_Wide_String");
      Check (To_Wide_Wide_String (WW) = (1 .. 100 => 'z'),
             "Set_Unbounded_Wide_Wide_String");
   exception
      when Storage_Error =>
         Check (False, "Set_Unbounded_Wide_String loses memory");
   end Wide_Strings;

   -------------
   -- Holding --
   -------------

   function Two return Integer;
   function Two return Integer is (2);
   pragma No_Inline (Two);

   package Lists is new Ada.Containers.Vectors (Positive, Holders.Holder,
                                                Holders."=");

   procedure Holding;
   procedure Holding is
      H : aliased Holders.Holder := Holders.To_Holder ((True, Two));
      L : Lists.Vector;
   begin
      Check (Holders.Get (H) = (True, 2), "Bounded_Holders To_Holder");
      Holders.Set (H, (True, Two + 1));
      Check (Holders.Get (H) = (True, 3), "Bounded_Holders Set");
      Check (Holders.Constant_Reference (H).Value = 3,
             "Bounded_Holders Constant_Reference");
      Holders.Set (H, (Full => False));
      Check (not Holders.Get (H).Full, "Bounded_Holders other variant");
      L.Append (H);
      L.Append (Holders.To_Holder ((True, Two)));
      Check (Holders.Get (L (2)) = (True, 2), "Bounded_Holders in a vector");
   end Holding;

   -----------
   -- COBOL --
   -----------

   type Money is delta 0.01 digits 6;
   package Moneys is new Decimal_Conversions (Money);

   type Digit is delta 1.0 digits 1;
   package One is new Decimal_Conversions (Digit);

   procedure Display;
   procedure Display is
      function Text (Value : Money; Format : Display_Format) return String is
        (To_Ada (Alphanumeric (Moneys.To_Display (Value, Format))));

      Error : constant := 99;
      Same  : Boolean := True;

      function Read (Item : Numeric; Format : Display_Format) return Integer;
      function Read (Item : Numeric; Format : Display_Format) return Integer is
      begin
         return Integer (One.To_Decimal (Item, Format));
      exception
         when Conversion_Error => return Error;
      end Read;
   begin
      Check (Text (0.05, Unsigned) = "000005", "COBOL leading zeros");
      Check (Text (0.0, Unsigned) = "000000", "COBOL zero");
      Check (Text (1234.56, Unsigned) = "123456", "COBOL all digits");
      Check (Text (-7.08, Leading_Separate) = "-000708", "COBOL sign");

      for V in -9 .. 9 loop
         Same := Same
           and then Read (One.To_Display (Digit (V), Leading_Nonseparate),
                          Leading_Nonseparate) = V
           and then Read (One.To_Display (Digit (V), Trailing_Nonseparate),
                          Trailing_Nonseparate) = V;
      end loop;
      Check (Same, "COBOL one digit with its sign");
      Check (Read ("18446744073709551621", Unsigned) = Error,
             "COBOL number of 2 ** 64 + 5");
      Check (not Moneys.Valid (Byte_Array'(1 .. 8 => 16#FF#),
                               High_Order_First_Unsigned),
             "COBOL number of 2 ** 64 - 1");
   end Display;

   ------------
   -- Packed --
   ------------

   use type Interfaces.Integer_32;
   subtype Integer_32 is Interfaces.Integer_32;

   --  Up to the 10 bytes that a number of 18 digits has, and one more

   Bytes : Storage_Array (1 .. 11);

   type Values is array (Positive range <>) of Interfaces.Integer_64;

   procedure Packed;
   procedure Packed is
      Good, Kept : Boolean := True;
      Largest    : Interfaces.Integer_64 := 0;
      Digit      : Interfaces.Integer_64;
      use type Interfaces.Integer_64;
   begin
      Bytes := (others => 16#EE#);
      Int32_To_Packed (1_234_567, Bytes'Address, 7);
      Check (Bytes (1 .. 5) = (16#12#, 16#34#, 16#56#, 16#7C#, 16#EE#),
             "packed 1_234_567");
      Int32_To_Packed (-11, Bytes'Address, 4);
      Check (Bytes (1 .. 3) = (16#00#, 16#01#, 16#1D#), "packed -11");

      for D in 1 .. 18 loop
         Digit := Interfaces.Integer_64 (D mod 10);
         Largest := Largest * 10 + Digit;
         for V of Values'(0, 1, 9, Largest / 10, Largest,
                          Interfaces.Integer_64 (10) ** D - 1,
                          0, -1, -9, -(Largest / 10), -Largest,
                          1 - Interfaces.Integer_64 (10) ** D)
         loop
            Bytes := (others => 16#EE#);
            if D in D32 then
               Int32_To_Packed (Integer_32 (V), Bytes'Address, D);
               Good := Good
                 and then Packed_To_Int32 (Bytes'Address, D) = Integer_32 (V);
            else
               Int64_To_Packed (V, Bytes'Address, D);
               Good := Good and then Packed_To_Int64 (Bytes'Address, D) = V;
            end if;
            Kept := Kept
              and then (for all B of
                          Bytes (Storage_Offset (Packed_Size (D)) + 1
                                   .. Bytes'Last) => B = 16#EE#);
         end loop;
      end loop;
      Check (Good, "packed 1 .. 18 digits");
      Check (Kept, "packed memory behind the number");
   end Packed;

   procedure Too_Large (Value : Integer_32; D : D32);
   procedure Too_Large (Value : Integer_32; D : D32) is
   begin
      Int32_To_Packed (Value, Bytes'Address, D);
      Check (False, "packed" & Value'Image & " in" & D'Image & " digits");
   exception
      when Constraint_Error =>
         Check (True, "packed" & Value'Image & " in" & D'Image & " digits");
   end Too_Large;

begin
   Storage;
   Storage_Controlled;
   Storage_Access;
   Wide_Strings;
   Holding;
   Display;
   Packed;
   Too_Large (10, 1);
   Too_Large (-100, 2);
   Too_Large (1_000, 3);
   Too_Large (Integer_32'First, 9);
   Finish;
end Library_Test;
