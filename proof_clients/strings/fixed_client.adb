--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Ada.Strings.Fixed; use Ada.Strings.Fixed;

package body Fixed_Client with SPARK_Mode is

   Digit : constant Character_Set :=
     To_Set (Character_Range'('0', '9'));

   procedure Put_Field (Item : String; Into : out Field) is
   begin
      Move (Item, Into);
   end Put_Field;

   procedure Put_Number (Item : String; Into : out Field) is
   begin
      Move (Item, Into, Justify => Right, Pad => '0');
   end Put_Number;

   procedure Put_Start (Item : String; Into : out Field) is
   begin
      Move (Item, Into, Drop => Right);
   end Put_Start;

   procedure Remove_Tag (Text : in out Line) is
   begin
      Delete (Text, 1, 4);
   end Remove_Tag;

   procedure Insert_Mark (Text : in out Line) is
   begin
      Insert (Text, 1, ">", Drop => Right);
   end Insert_Mark;

   procedure Overwrite_Start (Text : in out Line) is
   begin
      Overwrite (Text, 1, "OK");
   end Overwrite_Start;

   procedure Replace_First (Text : in out Line) is
   begin
      Replace_Slice (Text, 1, 3, "X");
   end Replace_First;

   procedure Keep_Start (Text : in out Line) is
   begin
      Head (Text, 4, Pad => '.');
   end Keep_Start;

   procedure Keep_End (Text : in out Line) is
   begin
      Tail (Text, 80);
   end Keep_End;

   procedure Trim_Line (Text : in out Line) is
   begin
      Trim (Text, Both);
   end Trim_Line;

   function Fields (Text : String) return Positive is
     (Count (Text, ",") + 1);

   function Pairs (Text : Line) return Natural is (Count (Text, "ab"));

   function Has_Digit (Text : String) return Boolean is
     (Count (Text, Digit) > 0);

   procedure Mark_All (Set : Character_Set; Table : out Line) is
      Members : constant Character_Sequence := To_Sequence (Set);
   begin
      Table := [others => '-'];
      for J in Members'Range loop
         Table (1 + J mod 80) := '*';
         pragma Loop_Invariant (for all C of Table => C in '-' | '*');
      end loop;
      pragma Assert (Members'Last <= 256);
   end Mark_All;

   function Largest (Set : Character_Set) return Character is
      Ranges : constant Character_Ranges := To_Ranges (Set);
   begin
      pragma Assert (for all R of Ranges => R.Low <= R.High);
      if Ranges'Last > 1 then
         pragma Assert (Ranges (1).High < Ranges (2).Low);
      end if;
      return (if Ranges'Length = 0
              then Character'First
              else Ranges (Ranges'Last).High);
   end Largest;

   procedure Pairs_Of (Map : Character_Mapping; Same : out Boolean) is
      From : constant Character_Sequence := To_Domain (Map);
      To   : constant Character_Sequence := To_Range (Map);
   begin
      Same := True;
      for J in From'Range loop
         Same := Same and then Value (Map, From (J)) = To (J);
         pragma Loop_Invariant (Same);
      end loop;
   end Pairs_Of;

end Fixed_Client;
