------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--           A D A . C H A R A C T E R S . C O N V E R S I O N S            --
--                                                                          --
--                                 S p e c                                  --
--                                                                          --
--          Copyright (C) 2005-2026, Free Software Foundation, Inc.         --
--                                                                          --
-- This specification is derived from the Ada Reference Manual for use with --
-- GNAT. The copyright notice above, and the license provisions that follow --
-- apply solely to the  contents of the part following the private keyword. --
--                                                                          --
-- GNAT is free software;  you can  redistribute it  and/or modify it under --
-- terms of the  GNU General Public License as published  by the Free Soft- --
-- ware  Foundation;  either version 3,  or (at your option) any later ver- --
-- sion.  GNAT is distributed in the hope that it will be useful, but WITH- --
-- OUT ANY WARRANTY;  without even the  implied warranty of MERCHANTABILITY --
-- or FITNESS FOR A PARTICULAR PURPOSE.                                     --
--                                                                          --
-- As a special exception under Section 7 of GPL version 3, you are granted --
-- additional permissions described in the GCC Runtime Library Exception,   --
-- version 3.1, as published by the Free Software Foundation.               --
--                                                                          --
-- You should have received a copy of the GNU General Public License and    --
-- a copy of the GCC Runtime Library Exception along with this program;     --
-- see the files COPYING3 and COPYING.RUNTIME respectively.  If not, see    --
-- <http://www.gnu.org/licenses/>.                                          --
--                                                                          --
-- GNAT was originally developed  by the GNAT team at  New York University. --
-- Extensive contributions were provided by Ada Core Technologies Inc.      --
--                                                                          --
------------------------------------------------------------------------------

--  The contracts of this unit are meant for analysis only, not for run-time
--  checking. This is enforced by setting the assertion policy to Ignore.

pragma Assertion_Policy (Post => Ignore);

package Ada.Characters.Conversions with
  SPARK_Mode
is
   pragma Pure;

   function Is_Character (Item : Wide_Character) return Boolean with
     Post => Is_Character'Result = (Wide_Character'Pos (Item) <= 16#FF#);

   function Is_String (Item : Wide_String) return Boolean with
     Post => Is_String'Result =
       (for all J in Item'Range => Is_Character (Item (J)));

   function Is_Character (Item : Wide_Wide_Character) return Boolean with
     Post => Is_Character'Result = (Wide_Wide_Character'Pos (Item) <= 16#FF#);

   function Is_String (Item : Wide_Wide_String) return Boolean with
     Post => Is_String'Result =
       (for all J in Item'Range => Is_Character (Item (J)));

   function Is_Wide_Character (Item : Wide_Wide_Character) return Boolean with
     Post => Is_Wide_Character'Result =
       (Wide_Wide_Character'Pos (Item) <= 16#FFFF#);

   function Is_Wide_String (Item : Wide_Wide_String) return Boolean with
     Post => Is_Wide_String'Result =
       (for all J in Item'Range => Is_Wide_Character (Item (J)));

   function To_Wide_Character (Item : Character) return Wide_Character with
     Post => To_Wide_Character'Result =
       Wide_Character'Val (Character'Pos (Item));

   function To_Wide_String (Item : String) return Wide_String with
     Post => To_Wide_String'Result'First = 1
       and then To_Wide_String'Result'Last = Item'Length
       and then
         (for all J in To_Wide_String'Result'Range =>
            To_Wide_String'Result (J) =
              To_Wide_Character (Item (Item'First + (J - 1))));

   function To_Wide_Wide_Character
     (Item : Character) return Wide_Wide_Character
   with
     Post => To_Wide_Wide_Character'Result =
       Wide_Wide_Character'Val (Character'Pos (Item));

   function To_Wide_Wide_String (Item : String) return Wide_Wide_String with
     Post => To_Wide_Wide_String'Result'First = 1
       and then To_Wide_Wide_String'Result'Last = Item'Length
       and then
         (for all J in To_Wide_Wide_String'Result'Range =>
            To_Wide_Wide_String'Result (J) =
              To_Wide_Wide_Character (Item (Item'First + (J - 1))));

   function To_Wide_Wide_Character
     (Item : Wide_Character) return Wide_Wide_Character
   with
     Post => To_Wide_Wide_Character'Result =
       Wide_Wide_Character'Val (Wide_Character'Pos (Item));

   function To_Wide_Wide_String
     (Item : Wide_String) return Wide_Wide_String
   with
     Post => To_Wide_Wide_String'Result'First = 1
       and then To_Wide_Wide_String'Result'Last = Item'Length
       and then
         (for all J in To_Wide_Wide_String'Result'Range =>
            To_Wide_Wide_String'Result (J) =
              To_Wide_Wide_Character (Item (Item'First + (J - 1))));

   function To_Character
     (Item       : Wide_Character;
      Substitute : Character := ' ') return Character
   with
     Post => To_Character'Result =
       (if Is_Character (Item) then
          Character'Val (Wide_Character'Pos (Item))
        else
          Substitute);

   function To_String
     (Item       : Wide_String;
      Substitute : Character := ' ') return String
   with
     Post => To_String'Result'First = 1
       and then To_String'Result'Last = Item'Length
       and then
         (for all J in To_String'Result'Range =>
            To_String'Result (J) =
              To_Character
                (Item (Item'First + (J - 1)), Substitute));

   function To_Character
     (Item       : Wide_Wide_Character;
      Substitute : Character := ' ') return Character
   with
     Post => To_Character'Result =
       (if Is_Character (Item) then
          Character'Val (Wide_Wide_Character'Pos (Item))
        else
          Substitute);

   function To_String
     (Item       : Wide_Wide_String;
      Substitute : Character := ' ') return String
   with
     Post => To_String'Result'First = 1
       and then To_String'Result'Last = Item'Length
       and then
         (for all J in To_String'Result'Range =>
            To_String'Result (J) =
              To_Character
                (Item (Item'First + (J - 1)), Substitute));

   function To_Wide_Character
     (Item       : Wide_Wide_Character;
      Substitute : Wide_Character := ' ') return Wide_Character
   with
     Post => To_Wide_Character'Result =
       (if Is_Wide_Character (Item) then
          Wide_Character'Val (Wide_Wide_Character'Pos (Item))
        else
          Substitute);

   function To_Wide_String
     (Item       : Wide_Wide_String;
      Substitute : Wide_Character := ' ') return Wide_String
   with
     Post => To_Wide_String'Result'First = 1
       and then To_Wide_String'Result'Last = Item'Length
       and then
         (for all J in To_Wide_String'Result'Range =>
            To_Wide_String'Result (J) =
              To_Wide_Character
                (Item (Item'First + (J - 1)), Substitute));

end Ada.Characters.Conversions;
