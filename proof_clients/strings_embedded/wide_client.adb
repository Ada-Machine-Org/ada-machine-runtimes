--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Ada.Strings.Wide_Fixed;       use Ada.Strings.Wide_Fixed;
with Ada.Wide_Characters.Handling; use Ada.Wide_Characters.Handling;

package body Wide_Client with SPARK_Mode is

   function Column (Text : Wide_String) return Wide_String is
     (Head (Text, 10));

   function Upper (Text : Wide_String) return Wide_String is
     (To_Upper (Text));

   function After_Equal (Text : Wide_String) return Wide_String is
      Place : constant Natural := Index (Text, "=");
   begin
      if Place = 0 then
         return "";
      end if;

      return Text (Place + 1 .. Text'Last);
   end After_Equal;

   function After_Arrow (Text : Wide_String) return Wide_String is
      Place : constant Natural := Index (Text, "=>");
   begin
      if Place = 0 then
         return "";
      end if;

      return Text (Place + 2 .. Text'Last);
   end After_Arrow;

   function First_Letter (Text : Wide_String) return Wide_Character is
      Place : constant Natural := Index_Non_Blank (Text);
   begin
      return (if Place = 0 then ' ' else Text (Place));
   end First_Letter;

   function Date (Day, Month : Wide_String) return Wide_String is
     (Insert (Replace_Slice ("dd.", 1, 2, Day), 4, Month));

   function Shout return Wide_String is (To_Upper ("Stop 1"));

   function Rule return Wide_String is (5 * '-');

end Wide_Client;
