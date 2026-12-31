--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  Text_Client: what an application proves with the contracts of
--  Ada.Strings.Unbounded, Ada.Characters.Conversions, Ada.Strings.UTF_Encoding
--  and the case insensitive comparisons

with Ada.Characters.Conversions; use Ada.Characters.Conversions;
with Ada.Strings.UTF_Encoding;   use Ada.Strings.UTF_Encoding;
with Ada.Strings.Unbounded;      use Ada.Strings.Unbounded;

package Text_Client with SPARK_Mode is

   function Dots (Text : Unbounded_String) return Natural with
     Post => Dots'Result <= Length (Text)
       and then (Dots'Result = 0) =
                  (for all C of To_String (Text) => C /= '.');

   function Widen (Text : String) return Wide_String with
     Post => Widen'Result'First = 1
       and then Widen'Result'Last = Text'Length
       and then Is_String (Widen'Result);

   function Narrow_Again (Text : String) return Boolean with
     Post => Narrow_Again'Result;
   --  A string comes back from Wide_String without a change

   function Ascii_Size (Text : String) return Natural with
     Pre  => Text'Length < 1000
       and then (for all C of Text => C <= '~'),
     Post => Ascii_Size'Result = Text'Length;
   --  UTF-8 needs no more characters

   function Utf_8_Buffer (Text : Wide_String) return String with
     Pre  => Text'Length <= 100,
     Post => Utf_8_Buffer'Result'First = 1
       and then Utf_8_Buffer'Result'Last in Text'Length .. 300;
   --  The largest size of the buffer is known

   function Characters_Of (Item : UTF_8_String) return Natural with
     Pre  => Item'Last < Positive'Last,
     Post => Characters_Of'Result <= Item'Length;

   function Through_Words (Text : String) return String with
     Pre  => Text'Length < 1000,
     Post => Through_Words'Result = Text;
   --  A string comes back from UTF-16 without a change

   function Through_Bytes (Text : String) return String with
     Pre  => Text'Length < 1000
       and then (for all C of Text => C <= '~'),
     Post => Through_Bytes'Result = Text;
   --  A string of ASCII comes back from UTF-8, chosen by the scheme

   function Scheme (Item : UTF_String) return Encoding_Scheme with
     Pre  => Item'Length = 0,
     Post => Scheme'Result = UTF_16LE;

   function Same_Name (Left, Right : String) return Boolean with
     Pre  => Left'Length /= Right'Length,
     Post => not Same_Name'Result;
   --  Case insensitive

   function Known (Command : String) return Boolean with
     Pre  => Command = "Reset",
     Post => Known'Result;

end Text_Client;
