with Ada.Containers.Bounded_Vectors;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Vectors;
with Ada.Strings.Hash;

package Instances is

   package Numbers is new Ada.Containers.Vectors (Positive, Integer);
   package Texts   is new Ada.Containers.Indefinite_Vectors (Positive, String);
   package Bounded is new Ada.Containers.Bounded_Vectors (Positive, Integer);
   package Maps    is new Ada.Containers.Indefinite_Hashed_Maps
     (String, Integer, Ada.Strings.Hash, "=");

end Instances;
