--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  Fixed_Client: what an application proves with the contracts of
--  Ada.Strings.Fixed, Ada.Strings.Search and Ada.Strings.Maps

with Ada.Strings;      use Ada.Strings;
with Ada.Strings.Maps; use Ada.Strings.Maps;

package Fixed_Client with SPARK_Mode is

   subtype Field is String (1 .. 8);
   subtype Line  is String (1 .. 80);

   procedure Put_Field (Item : String; Into : out Field) with
     Pre  => Item'Length <= Field'Length,
     Post =>
       (for all J in Field'Range =>
          Into (J) = (if J <= Item'Length
                      then Item (Item'First + (J - 1))
                      else ' '));
   --  No exception, as Item fits

   procedure Put_Number (Item : String; Into : out Field) with
     Pre  => Item'Length in 1 .. Field'Length,
     Post => Into (Field'Last) = Item (Item'Last)
       and then (if Item'Length < Field'Length then Into (1) = '0');
   --  At the right end, after zeros

   procedure Put_Start (Item : String; Into : out Field) with
     Pre  => Item'Length > Field'Length,
     Post => Into (1) = Item (Item'First)
       and then Into (8) = Item (Item'First + 7);
   --  The rest of Item is dropped

   procedure Remove_Tag (Text : in out Line) with
     Post => (for all J in Line'Range =>
                Text (J) = (if J <= 76 then Text'Old (J + 4) else ' '));
   --  Deletes the first four characters

   procedure Insert_Mark (Text : in out Line) with
     Post => Text (1) = '>' and then Text (2) = Text'Old (1)
       and then Text (80) = Text'Old (79);

   procedure Overwrite_Start (Text : in out Line) with
     Post => Text (1 .. 2) = "OK" and then Text (80) = Text'Old (80);

   procedure Replace_First (Text : in out Line) with
     Post => Text (1) = 'X' and then Text (2) = Text'Old (4)
       and then Text (80) = ' ';
   --  Three characters by one

   procedure Keep_Start (Text : in out Line) with
     Post => Text (4) = Text'Old (4) and then Text (5) = '.';

   procedure Keep_End (Text : in out Line) with
     Post => Text (80) = Text'Old (80) and then Text (1) = Text'Old (1);

   procedure Trim_Line (Text : in out Line) with
     Post =>
       (if (for all C of Text'Old => C /= ' ') then Text = Text'Old);

   function Fields (Text : String) return Positive with
     Pre  => Text'Length < Natural'Last,
     Post => Fields'Result <= Text'Length + 1;
   --  The number of fields that are separated by commas

   function Pairs (Text : Line) return Natural with
     Post => Pairs'Result <= 40;
   --  Pattern "ab"

   function Has_Digit (Text : String) return Boolean with
     Post =>
       Has_Digit'Result = (for some C of Text => C in '0' .. '9');

   procedure Mark_All (Set : Character_Set; Table : out Line) with
     Post => (for all C of Table => C in '-' | '*');
   --  Uses the bounds of To_Sequence

   function Largest (Set : Character_Set) return Character with
     Pre => Set /= Null_Set;
   --  Uses the bounds and the order of To_Ranges

   procedure Pairs_Of (Map : Character_Mapping; Same : out Boolean) with
     Post => Same;
   --  To_Domain and To_Range have the same bounds

end Fixed_Client;
