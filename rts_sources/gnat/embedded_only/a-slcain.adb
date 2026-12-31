------------------------------------------------------------------------------
--                                                                          --
--                         GNAT LIBRARY COMPONENTS                          --
--                                                                          --
--                    ADA.STRINGS.LESS_CASE_INSENSITIVE                     --
--                                                                          --
--                                 B o d y                                  --
--                                                                          --
--          Copyright (C) 2004-2026, Free Software Foundation, Inc.         --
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
-- This unit was originally developed by Matthew J Heaney.                  --
------------------------------------------------------------------------------

--  Ghost code, loop invariants and assertions in this unit are meant for
--  analysis only, not for run-time checking. This is enforced by setting the
--  assertion policy to Ignore.

pragma Assertion_Policy (Ghost          => Ignore,
                         Assert         => Ignore,
                         Loop_Invariant => Ignore,
                         Loop_Variant   => Ignore);

with Ada.Characters.Handling; use Ada.Characters.Handling;

function Ada.Strings.Less_Case_Insensitive
  (Left, Right : String) return Boolean
with SPARK_Mode
is
   LI : Integer := Left'First;
   RI : Integer := Right'First;

   LC, RC : Character;

   procedure Lemma_Different (K : Natural) with
     Ghost,
     Pre  =>
       K < Left'Length
         and then K < Right'Length
         and then
           (for all J in 0 .. K - 1 =>
              To_Lower (Left (Left'First + J)) =
                To_Lower (Right (Right'First + J)))
         and then To_Lower (Left (Left'First + K))
                    /= To_Lower (Right (Right'First + K)),
     Post =>
       (To_Lower (Left) < To_Lower (Right)) =
         (To_Lower (Left (Left'First + K)) <
            To_Lower (Right (Right'First + K)));
   --  The first character that differs gives the order

   procedure Lemma_Prefix with
     Ghost,
     Pre  =>
       (for all J in 0 .. Integer'Min (Left'Length, Right'Length) - 1 =>
          To_Lower (Left (Left'First + J)) =
            To_Lower (Right (Right'First + J))),
     Post =>
       (To_Lower (Left) < To_Lower (Right)) = (Left'Length < Right'Length);
   --  Otherwise the shorter string is less

   procedure Lemma_Different (K : Natural) is
   begin
      pragma Assert
        (for all J in 1 .. K => To_Lower (Left) (J) = To_Lower (Right) (J));
      pragma Assert
        (To_Lower (Left) (K + 1) = To_Lower (Left (Left'First + K)));
      pragma Assert
        (To_Lower (Right) (K + 1) = To_Lower (Right (Right'First + K)));
   end Lemma_Different;

   procedure Lemma_Prefix is
   begin
      pragma Assert
        (for all J in 1 .. Integer'Min (Left'Length, Right'Length) =>
           To_Lower (Left) (J) = To_Lower (Right) (J));
   end Lemma_Prefix;

begin
   if LI > Left'Last then
      return RI <= Right'Last;
   end if;

   if RI > Right'Last then
      return False;
   end if;

   loop
      pragma Loop_Invariant
        (LI in Left'Range
           and then RI in Right'Range
           and then LI - Left'First = RI - Right'First);
      pragma Loop_Invariant
        (for all K in 0 .. LI - Left'First - 1 =>
           To_Lower (Left (Left'First + K)) =
             To_Lower (Right (Right'First + K)));
      pragma Loop_Variant (Increases => LI);

      LC := To_Lower (Left (LI));
      RC := To_Lower (Right (RI));

      if LC < RC then
         Lemma_Different (LI - Left'First);
         return True;
      end if;

      if LC > RC then
         Lemma_Different (LI - Left'First);
         return False;
      end if;

      if LI = Left'Last then
         Lemma_Prefix;
         return RI < Right'Last;
      end if;

      if RI = Right'Last then
         Lemma_Prefix;
         return False;
      end if;

      LI := LI + 1;
      RI := RI + 1;
   end loop;
end Ada.Strings.Less_Case_Insensitive;
