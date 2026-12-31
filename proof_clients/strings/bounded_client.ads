--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  Bounded_Client: what an application proves with the contracts of
--  Ada.Strings.Bounded

pragma SPARK_Mode;

with Ada.Strings.Bounded;

package Bounded_Client is

   package Names is new Ada.Strings.Bounded.Generic_Bounded_Length (20);
   use Names;

   function First (Name : Bounded_String) return Character with
     Pre  => Length (Name) > 0,
     Post => First'Result = To_String (Name) (1);

   function Middle (Name : Bounded_String) return String with
     Pre  => Length (Name) >= 5,
     Post => Middle'Result'First = 2 and then Middle'Result'Last = 5
       and then (for all J in 2 .. 5 =>
                   Middle'Result (J) = To_String (Name) (J));

   function Dots (Name : Bounded_String) return Natural with
     Post => Dots'Result <= 20
       and then (Dots'Result = 0) =
                  (for all C of To_String (Name) => C /= '.');

end Bounded_Client;
