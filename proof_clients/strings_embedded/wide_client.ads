--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  Wide_Client: what an application proves with the contracts of
--  Ada.Strings.Wide_Fixed and Ada.Wide_Characters.Handling

package Wide_Client with SPARK_Mode is

   function Column (Text : Wide_String) return Wide_String with
     Post => Column'Result'First = 1 and then Column'Result'Last = 10
       and then (if Text'Length < 10 then Column'Result (10) = ' ');
   --  Exactly ten characters

   function Upper (Text : Wide_String) return Wide_String with
     Post => Upper'Result'First = Text'First
       and then Upper'Result'Last = Text'Last;

   function After_Equal (Text : Wide_String) return Wide_String with
     Pre  => Text'Last < Positive'Last,
     Post => After_Equal'Result'Length <= Text'Length;

   function After_Arrow (Text : Wide_String) return Wide_String with
     Pre  => Text'Last < Positive'Last,
     Post => After_Arrow'Result'Length <= Text'Length;
   --  The text after a separator of two characters

   function First_Letter (Text : Wide_String) return Wide_Character with
     Post => (if (for some C of Text => C /= ' ')
              then First_Letter'Result /= ' ');

   function Date (Day, Month : Wide_String) return Wide_String with
     Pre  => Day'First = 1 and then Day'Last = 2
       and then Month'First = 1 and then Month'Last = 2,
     Post => Date'Result = Day & '.' & Month;

   function Shout return Wide_String with
     Post => Shout'Result = "STOP 1";

   function Rule return Wide_String with
     Post => Rule'Result = "-----";

end Wide_Client;
