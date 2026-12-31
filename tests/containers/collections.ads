--  Instances of containers

with Ada.Containers.Hashed_Maps;
with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Ordered_Sets;
with Ada.Containers.Vectors;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Collections is

   package Numbers is new Ada.Containers.Vectors (Positive, Integer);
   package Sorting is new Numbers.Generic_Sorting;

   package Number_Sets is new Ada.Containers.Ordered_Sets (Integer);

   package Texts is new Ada.Containers.Indefinite_Vectors (Positive, String);
   --  Not of a class-wide type: its streams need System.Strings.Stream_Ops,
   --  which no embedded runtime has

   function Hash (Key : Unbounded_String) return Ada.Containers.Hash_Type is
     (Ada.Strings.Hash (To_String (Key)));

   package Counters is new Ada.Containers.Hashed_Maps
     (Unbounded_String, Natural, Hash, "=");

end Collections;
