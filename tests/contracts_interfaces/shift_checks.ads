--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  Shift_Checks: the shifts and rotations of Interfaces for one type, compared
--  with steps of one bit

generic
   type T is mod <>;
   with function Shift_Left (Value : T; Amount : Natural) return T is <>;
   with function Shift_Right (Value : T; Amount : Natural) return T is <>;
   with function Shift_Right_Arithmetic
     (Value : T; Amount : Natural) return T is <>;
   with function Rotate_Left (Value : T; Amount : Natural) return T is <>;
   with function Rotate_Right (Value : T; Amount : Natural) return T is <>;
package Shift_Checks is

   procedure Run (Name : String);

end Shift_Checks;
