------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--                     ADA.NUMERICS.GENERIC_REAL_ARRAYS                     --
--                                                                          --
--                                 S p e c                                  --
--                                                                          --
--          Copyright (C) 2009-2026, Free Software Foundation, Inc.         --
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

generic
   type Real is digits <>;
package Ada.Numerics.Generic_Real_Arrays is
   pragma Pure (Generic_Real_Arrays);

   --  The contracts are for analysis only. They are not executed, and the
   --  exceptions of the Reference Manual are raised as before. A value is
   --  given where it cannot overflow for any actual of Real: for a sum if the
   --  operands are at most Real'Base'Last / 2.0, for a product or a quotient
   --  if they are between 1.0E-15 and 1.0E15. Without a value, the result can
   --  be an infinity.

   pragma Assertion_Policy (Pre => Ignore, Post => Ignore);

   --  Types

   type Real_Vector is array (Integer range <>) of Real'Base;
   type Real_Matrix is array (Integer range <>, Integer range <>) of Real'Base;

   --  Subprograms for Real_Vector types

   --  Real_Vector arithmetic operations

   function "+"   (Right : Real_Vector)       return Real_Vector
   with
     Global => null,
     Post   => "+"'Result'First = Right'First
       and then "+"'Result'Last = Right'Last
       and then (for all J in Right'Range =>
                   "+"'Result (J) = Right (J));

   function "-"   (Right : Real_Vector)       return Real_Vector
   with
     Global => null,
     Post   => "-"'Result'First = Right'First
       and then "-"'Result'Last = Right'Last
       and then (for all J in Right'Range =>
                   "-"'Result (J) = -Right (J));

   function "abs" (Right : Real_Vector)       return Real_Vector
   with
     Global => null,
     Post   => "abs"'Result'First = Right'First
       and then "abs"'Result'Last = Right'Last
       and then (for all J in Right'Range =>
                   "abs"'Result (J) = abs Right (J));

   function "+"   (Left, Right : Real_Vector) return Real_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length,
     Post   => "+"'Result'First = Left'First
       and then "+"'Result'Last = Left'Last
       and then
         (if Left'First = Right'First then
              (for all J in Left'Range =>
                 (if abs Left (J) <= Real'Base'Last / 2.0
                    and then abs Right (J) <= Real'Base'Last / 2.0
                  then "+"'Result (J) = Left (J) + Right (J))));

   function "-"   (Left, Right : Real_Vector) return Real_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length,
     Post   => "-"'Result'First = Left'First
       and then "-"'Result'Last = Left'Last
       and then
         (if Left'First = Right'First then
              (for all J in Left'Range =>
                 (if abs Left (J) <= Real'Base'Last / 2.0
                    and then abs Right (J) <= Real'Base'Last / 2.0
                  then "-"'Result (J) = Left (J) - Right (J))));

   function "*"   (Left, Right : Real_Vector) return Real'Base
   with
     Global => null,
     Pre    => Left'Length = Right'Length,
     Post   => (if Left'Length = 0 then "*"'Result = 0.0);

   function "abs" (Right : Real_Vector)       return Real'Base
   with
     Global => null,
     Post   => "abs"'Result >= 0.0;

   --  Real_Vector scaling operations

   function "*" (Left : Real'Base;   Right : Real_Vector) return Real_Vector
   with
     Global => null,
     Post   => "*"'Result'First = Right'First
       and then "*"'Result'Last = Right'Last
       and then (for all J in Right'Range =>
                   (if abs Left <= 1.0E15
                      and then abs Right (J) <= 1.0E15
                    then "*"'Result (J) = Left * Right (J)));

   function "*" (Left : Real_Vector; Right : Real'Base)   return Real_Vector
   with
     Global => null,
     Post   => "*"'Result'First = Left'First
       and then "*"'Result'Last = Left'Last
       and then (for all J in Left'Range =>
                   (if abs Left (J) <= 1.0E15
                      and then abs Right <= 1.0E15
                    then "*"'Result (J) = Left (J) * Right));

   function "/" (Left : Real_Vector; Right : Real'Base)   return Real_Vector
   with
     Global => null,
     Pre    => Right /= 0.0,
     Post   => "/"'Result'First = Left'First
       and then "/"'Result'Last = Left'Last
       and then (for all J in Left'Range =>
                   (if abs Left (J) <= 1.0E15 and then abs Right >= 1.0E-15
                    then "/"'Result (J) = Left (J) / Right));

   --  Other Real_Vector operations

   function Unit_Vector
     (Index : Integer;
      Order : Positive;
      First : Integer := 1) return Real_Vector
   with
     Global => null,
     Pre    => First <= Integer'Last - Order + 1
       and then Index in First .. First + (Order - 1),
     Post   => Unit_Vector'Result'First = First
       and then Unit_Vector'Result'Last = First + (Order - 1)
       and then (for all J in First .. First + (Order - 1) =>
                   Unit_Vector'Result (J) =
                     (if J = Index then 1.0 else 0.0));

   --  Subprograms for Real_Matrix types

   --  Real_Matrix arithmetic operations

   function "+"       (Right : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Post   => "+"'Result'First (1) = Right'First (1)
       and then "+"'Result'Last (1) = Right'Last (1)
       and then "+"'Result'First (2) = Right'First (2)
       and then "+"'Result'Last (2) = Right'Last (2)
       and then (for all J in Right'Range (1) =>
                   (for all K in Right'Range (2) =>
                      "+"'Result (J, K) = Right (J, K)));

   function "-"       (Right : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Post   => "-"'Result'First (1) = Right'First (1)
       and then "-"'Result'Last (1) = Right'Last (1)
       and then "-"'Result'First (2) = Right'First (2)
       and then "-"'Result'Last (2) = Right'Last (2)
       and then (for all J in Right'Range (1) =>
                   (for all K in Right'Range (2) =>
                      "-"'Result (J, K) = -Right (J, K)));

   function "abs"     (Right : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Post   => "abs"'Result'First (1) = Right'First (1)
       and then "abs"'Result'Last (1) = Right'Last (1)
       and then "abs"'Result'First (2) = Right'First (2)
       and then "abs"'Result'Last (2) = Right'Last (2)
       and then (for all J in Right'Range (1) =>
                   (for all K in Right'Range (2) =>
                      "abs"'Result (J, K) = abs Right (J, K)));

   function Transpose (X     : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Post   => Transpose'Result'First (1) = X'First (2)
       and then Transpose'Result'Last (1) = X'Last (2)
       and then Transpose'Result'First (2) = X'First (1)
       and then Transpose'Result'Last (2) = X'Last (1)
       and then (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      Transpose'Result (K, J) = X (J, K)));

   function "+" (Left, Right : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Pre    => Left'Length (1) = Right'Length (1)
       and then Left'Length (2) = Right'Length (2),
     Post   => "+"'Result'First (1) = Left'First (1)
       and then "+"'Result'Last (1) = Left'Last (1)
       and then "+"'Result'First (2) = Left'First (2)
       and then "+"'Result'Last (2) = Left'Last (2)
       and then
         (if Left'First (1) = Right'First (1)
              and then Left'First (2) = Right'First (2)
            then
              (for all J in Left'Range (1) =>
                 (for all K in Left'Range (2) =>
                    (if abs Left (J, K) <= Real'Base'Last / 2.0
                       and then abs Right (J, K) <= Real'Base'Last / 2.0
                     then "+"'Result (J, K) =
                            Left (J, K) + Right (J, K)))));

   function "-" (Left, Right : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Pre    => Left'Length (1) = Right'Length (1)
       and then Left'Length (2) = Right'Length (2),
     Post   => "-"'Result'First (1) = Left'First (1)
       and then "-"'Result'Last (1) = Left'Last (1)
       and then "-"'Result'First (2) = Left'First (2)
       and then "-"'Result'Last (2) = Left'Last (2)
       and then
         (if Left'First (1) = Right'First (1)
              and then Left'First (2) = Right'First (2)
            then
              (for all J in Left'Range (1) =>
                 (for all K in Left'Range (2) =>
                    (if abs Left (J, K) <= Real'Base'Last / 2.0
                       and then abs Right (J, K) <= Real'Base'Last / 2.0
                     then "-"'Result (J, K) =
                            Left (J, K) - Right (J, K)))));

   function "*" (Left, Right : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Pre    => Left'Length (2) = Right'Length (1),
     Post   => "*"'Result'First (1) = Left'First (1)
       and then "*"'Result'Last (1) = Left'Last (1)
       and then "*"'Result'First (2) = Right'First (2)
       and then "*"'Result'Last (2) = Right'Last (2);

   function "*" (Left, Right : Real_Vector) return Real_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Left'First
       and then "*"'Result'Last (1) = Left'Last
       and then "*"'Result'First (2) = Right'First
       and then "*"'Result'Last (2) = Right'Last
       and then (for all J in Left'Range =>
                   (for all K in Right'Range =>
                      (if abs Left (J) <= 1.0E15
                         and then abs Right (K) <= 1.0E15
                       then "*"'Result (J, K) = Left (J) * Right (K))));

   function "*" (Left : Real_Vector; Right : Real_Matrix) return Real_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length (1),
     Post   => "*"'Result'First = Right'First (2)
       and then "*"'Result'Last = Right'Last (2);

   function "*" (Left : Real_Matrix; Right : Real_Vector) return Real_Vector
   with
     Global => null,
     Pre    => Left'Length (2) = Right'Length,
     Post   => "*"'Result'First = Left'First (1)
       and then "*"'Result'Last = Left'Last (1);

   --  Real_Matrix scaling operations

   function "*" (Left : Real'Base;   Right : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Right'First (1)
       and then "*"'Result'Last (1) = Right'Last (1)
       and then "*"'Result'First (2) = Right'First (2)
       and then "*"'Result'Last (2) = Right'Last (2)
       and then (for all J in Right'Range (1) =>
                   (for all K in Right'Range (2) =>
                      (if abs Left <= 1.0E15
                         and then abs Right (J, K) <= 1.0E15
                       then "*"'Result (J, K) = Left * Right (J, K))));

   function "*" (Left : Real_Matrix; Right : Real'Base)   return Real_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Left'First (1)
       and then "*"'Result'Last (1) = Left'Last (1)
       and then "*"'Result'First (2) = Left'First (2)
       and then "*"'Result'Last (2) = Left'Last (2)
       and then (for all J in Left'Range (1) =>
                   (for all K in Left'Range (2) =>
                      (if abs Left (J, K) <= 1.0E15
                         and then abs Right <= 1.0E15
                       then "*"'Result (J, K) = Left (J, K) * Right)));

   function "/" (Left : Real_Matrix; Right : Real'Base)   return Real_Matrix
   with
     Global => null,
     Pre    => Right /= 0.0,
     Post   => "/"'Result'First (1) = Left'First (1)
       and then "/"'Result'Last (1) = Left'Last (1)
       and then "/"'Result'First (2) = Left'First (2)
       and then "/"'Result'Last (2) = Left'Last (2)
       and then (for all J in Left'Range (1) =>
                   (for all K in Left'Range (2) =>
                      (if abs Left (J, K) <= 1.0E15
                         and then abs Right >= 1.0E-15
                       then "/"'Result (J, K) = Left (J, K) / Right)));

   --  Real_Matrix inversion and related operations. Constraint_Error is also
   --  raised for a singular matrix; no precondition tells that.

   function Solve (A : Real_Matrix; X : Real_Vector) return Real_Vector
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then A'Length (1) = X'Length,
     Post   => Solve'Result'First = A'First (2)
       and then Solve'Result'Last = A'Last (2);

   function Solve (A, X : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then A'Length (1) = X'Length (1),
     Post   => Solve'Result'First (1) = A'First (2)
       and then Solve'Result'Last (1) = A'Last (2)
       and then Solve'Result'First (2) = X'First (2)
       and then Solve'Result'Last (2) = X'Last (2);

   function Inverse (A : Real_Matrix) return Real_Matrix
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then A'Length (1) > 0,
     Post   => Inverse'Result'First (1) = A'First (2)
       and then Inverse'Result'Last (1) = A'Last (2)
       and then Inverse'Result'First (2) = A'First (1)
       and then Inverse'Result'Last (2) = A'Last (1);

   function Determinant (A : Real_Matrix) return Real'Base
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2);

   --  Eigenvalues and vectors of a real symmetric matrix

   function Eigenvalues (A : Real_Matrix) return Real_Vector
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then A = Transpose (A),
     Post   => Eigenvalues'Result'First = A'First (1)
       and then Eigenvalues'Result'Last = A'Last (1)
       and then (for all J in A'Range (1) =>
                   (for all K in J .. A'Last (1) =>
                      Eigenvalues'Result (J) >= Eigenvalues'Result (K)));

   procedure Eigensystem
     (A       : Real_Matrix;
      Values  : out Real_Vector;
      Vectors : out Real_Matrix)
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then Values'Length = A'Length (1)
       and then Vectors'Length (1) = A'Length (1)
       and then Vectors'Length (2) = A'Length (1)
       and then A = Transpose (A),
     Post   => (for all J in Values'Range =>
         (for all K in J .. Values'Last =>
            Values (J) >= Values (K))),
     Always_Terminates;

   --  Other Real_Matrix operations

   function Unit_Matrix
     (Order   : Positive;
      First_1 : Integer := 1;
      First_2 : Integer := 1) return Real_Matrix
   with
     Global => null,
     Pre    => First_1 <= Integer'Last - Order + 1
       and then First_2 <= Integer'Last - Order + 1,
     Post   => Unit_Matrix'Result'First (1) = First_1
       and then Unit_Matrix'Result'Last (1) = First_1 + (Order - 1)
       and then Unit_Matrix'Result'First (2) = First_2
       and then Unit_Matrix'Result'Last (2) = First_2 + (Order - 1)
       and then (for all J in 0 .. Order - 1 =>
                   (for all K in 0 .. Order - 1 =>
                      Unit_Matrix'Result (First_1 + J, First_2 + K) =
                        (if J = K then 1.0 else 0.0)));

private
   --  The following operations are either relatively simple compared to the
   --  expense of returning unconstrained arrays, or are just function wrappers
   --  calling procedures implementing the actual operation. By having the
   --  front end inline these, the expense of the unconstrained returns
   --  can be avoided.

   --  Note: We use an extended return statement in their implementation to
   --  allow the frontend to inline these functions.

   pragma Inline ("+");
   pragma Inline ("-");
   pragma Inline ("*");
   pragma Inline ("/");
   pragma Inline ("abs");
   pragma Inline (Eigenvalues);
   pragma Inline (Inverse);
   pragma Inline (Solve);
   pragma Inline (Transpose);
   pragma Inline (Unit_Matrix);
   pragma Inline (Unit_Vector);
end Ada.Numerics.Generic_Real_Arrays;
