--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Ada.Strings.Equal_Case_Insensitive;
with Ada.Strings.Maps;
with Ada.Strings.UTF_Encoding.Strings;
with Ada.Strings.UTF_Encoding.Wide_Strings;

package body Text_Client with SPARK_Mode is

   function Dots (Text : Unbounded_String) return Natural is
     (Count (Text, Ada.Strings.Maps.To_Set ('.')));

   function Widen (Text : String) return Wide_String is
     (To_Wide_String (Text));

   function Narrow_Again (Text : String) return Boolean is
      Wide : constant Wide_String := To_Wide_String (Text);
      Back : constant String := To_String (Wide);
   begin
      pragma Assert (Back'Length = Text'Length);
      return (for all J in Text'Range =>
                Back (J - Text'First + 1) = Text (J));
   end Narrow_Again;

   function Ascii_Size (Text : String) return Natural is
      Item : constant UTF_8_String :=
        Ada.Strings.UTF_Encoding.Strings.Encode (Text);
   begin
      return Item'Length;
   end Ascii_Size;

   function Utf_8_Buffer (Text : Wide_String) return String is
     (Ada.Strings.UTF_Encoding.Wide_Strings.Encode (Text));

   function Characters_Of (Item : UTF_8_String) return Natural is
      Text : constant Wide_String :=
        Ada.Strings.UTF_Encoding.Wide_Strings.Decode (Item);
   begin
      return Text'Last;
   end Characters_Of;

   function Through_Words (Text : String) return String is
      Item : constant UTF_16_Wide_String :=
        Ada.Strings.UTF_Encoding.Strings.Encode (Text, Output_BOM => True);
   begin
      return Ada.Strings.UTF_Encoding.Strings.Decode (Item);
   end Through_Words;

   function Through_Bytes (Text : String) return String is
      Item : constant UTF_String :=
        Ada.Strings.UTF_Encoding.Strings.Encode (Text, UTF_8);
   begin
      return Ada.Strings.UTF_Encoding.Strings.Decode (Item, UTF_8);
   end Through_Bytes;

   function Scheme (Item : UTF_String) return Encoding_Scheme is
     (Encoding (Item, Default => UTF_16LE));

   function Same_Name (Left, Right : String) return Boolean is
     (Ada.Strings.Equal_Case_Insensitive (Left, Right));

   function Known (Command : String) return Boolean is
     (Ada.Strings.Equal_Case_Insensitive (Command, "RESET"));

end Text_Client;
