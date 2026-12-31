with Ada.Numerics.Generic_Real_Arrays;

--  Checks of the postconditions of Generic_Real_Arrays for one type

generic
   type Real is digits <>;
   with package Arrays is new Ada.Numerics.Generic_Real_Arrays (Real);
   Name : String;
package Vector_Checks is

   procedure Run;

end Vector_Checks;
