------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--                   ADA.NUMERICS.GENERIC_COMPLEX_ARRAYS                    --
--                                                                          --
--                                 S p e c                                  --
--                                                                          --
-- This specification is derived from the Ada Reference Manual for use with --
-- GNAT.  In accordance with the copyright of that document, you can freely --
-- copy and modify this specification,  provided that if you redistribute a --
-- modified version,  any changes that you have made are clearly indicated. --
--                                                                          --
------------------------------------------------------------------------------

--  Changed from the original: the contracts

with Ada.Numerics.Generic_Real_Arrays, Ada.Numerics.Generic_Complex_Types;

generic
   with package Real_Arrays is new Ada.Numerics.Generic_Real_Arrays (<>);
   use Real_Arrays;
   with package Complex_Types is new Ada.Numerics.Generic_Complex_Types (Real);
   use Complex_Types;
package Ada.Numerics.Generic_Complex_Arrays is
   pragma Pure (Generic_Complex_Arrays);

   --  The contracts are for analysis only. They are not executed, and the
   --  exceptions of the Reference Manual are raised as before.

   pragma Assertion_Policy (Pre => Ignore, Post => Ignore);

   --  Types

   type Complex_Vector is array (Integer range <>) of Complex;
   type Complex_Matrix is
     array (Integer range <>, Integer range <>) of Complex;

   --  Subprograms for Complex_Vector types
   --  Complex_Vector selection, conversion and composition operations

   function Re (X : Complex_Vector) return Real_Vector
   with
     Global => null,
     Post   => Re'Result'First = X'First
       and then Re'Result'Last = X'Last
       and then (for all J in X'Range =>
                   Re'Result (J) = X (J).Re);

   function Im (X : Complex_Vector) return Real_Vector
   with
     Global => null,
     Post   => Im'Result'First = X'First
       and then Im'Result'Last = X'Last
       and then (for all J in X'Range =>
                   Im'Result (J) = X (J).Im);

   procedure Set_Re (X : in out Complex_Vector; Re : Real_Vector)
   with
     Global => null,
     Pre    => X'Length = Re'Length,
     Post   => (for all J in X'Range =>
                   X (J).Im = X'Old (J).Im)
       and then (if X'First = Re'First
                 then
                   (for all J in X'Range =>
                      X (J).Re = Re (J))),
     Always_Terminates;

   procedure Set_Im (X : in out Complex_Vector; Im : Real_Vector)
   with
     Global => null,
     Pre    => X'Length = Im'Length,
     Post   => (for all J in X'Range =>
                   X (J).Re = X'Old (J).Re)
       and then (if X'First = Im'First
                 then
                   (for all J in X'Range =>
                      X (J).Im = Im (J))),
     Always_Terminates;

   function Compose_From_Cartesian
     (Re : Real_Vector) return Complex_Vector
   with
     Global => null,
     Post   => Compose_From_Cartesian'Result'First = Re'First
       and then Compose_From_Cartesian'Result'Last = Re'Last
       and then (for all J in Re'Range =>
                   Compose_From_Cartesian'Result (J) =
                          (Re (J), 0.0));

   function Compose_From_Cartesian
     (Re, Im : Real_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Re'Length = Im'Length,
     Post   => Compose_From_Cartesian'Result'First = Re'First
       and then Compose_From_Cartesian'Result'Last = Re'Last
       and then (if Re'First = Im'First
                 then
                   (for all J in Re'Range =>
                      Compose_From_Cartesian'Result (J) =
                          (Re (J), Im (J))));

   function Modulus (X : Complex_Vector) return Real_Vector
   with
     Global => null,
     Post   => Modulus'Result'First = X'First
       and then Modulus'Result'Last = X'Last
       and then (for all J in X'Range =>
                   Modulus'Result (J) = Modulus (X (J)));

   function "abs" (Right : Complex_Vector) return Real_Vector renames Modulus;
   function Argument (X : Complex_Vector) return Real_Vector
   with
     Global => null,
     Post   => Argument'Result'First = X'First
       and then Argument'Result'Last = X'Last
       and then (for all J in X'Range =>
                   Argument'Result (J) = Argument (X (J)));

   function Argument
     (X     : Complex_Vector;
      Cycle : Real'Base) return Real_Vector
   with
     Global => null,
     Pre    => Cycle > 0.0,
     Post   => Argument'Result'First = X'First
       and then Argument'Result'Last = X'Last
       and then (for all J in X'Range =>
                   Argument'Result (J) = Argument (X (J), Cycle));

   function Compose_From_Polar
     (Modulus, Argument : Real_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Modulus'Length = Argument'Length,
     Post   => Compose_From_Polar'Result'First = Modulus'First
       and then Compose_From_Polar'Result'Last = Modulus'Last;

   function Compose_From_Polar
     (Modulus, Argument : Real_Vector;
      Cycle             : Real'Base) return Complex_Vector
   with
     Global => null,
     Pre    => Modulus'Length = Argument'Length
       and then Cycle > 0.0,
     Post   => Compose_From_Polar'Result'First = Modulus'First
       and then Compose_From_Polar'Result'Last = Modulus'Last;

   --  Complex_Vector arithmetic operations

   function "+" (Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Post   => "+"'Result'First = Right'First
       and then "+"'Result'Last = Right'Last
       and then (for all J in Right'Range =>
                   "+"'Result (J) = Right (J));

   function "-" (Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Post   => "-"'Result'First = Right'First
       and then "-"'Result'Last = Right'Last
       and then (for all J in Right'Range =>
                   "-"'Result (J) =
                           (-Right (J).Re, -Right (J).Im));

   function Conjugate (X : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Post   => Conjugate'Result'First = X'First
       and then Conjugate'Result'Last = X'Last
       and then (for all J in X'Range =>
                   Conjugate'Result (J) = (X (J).Re, -X (J).Im));

   function "+" (Left, Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length,
     Post   => "+"'Result'First = Left'First
       and then "+"'Result'Last = Left'Last
       and then (if Left'First = Right'First then
                   (for all J in Left'Range =>
                      "+"'Result (J) =
                        Left (J) + Right (J)));

   function "-" (Left, Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length,
     Post   => "-"'Result'First = Left'First
       and then "-"'Result'Last = Left'Last
       and then (if Left'First = Right'First then
                   (for all J in Left'Range =>
                      "-"'Result (J) =
                        Left (J) - Right (J)));

   function "*" (Left, Right : Complex_Vector) return Complex
   with
     Global => null,
     Pre    => Left'Length = Right'Length;

   function "abs" (Right : Complex_Vector) return Real'Base
   with
     Global => null,
     Post   => "abs"'Result >= 0.0;

   --  Mixed Real_Vector and Complex_Vector arithmetic operations

   function "+"
     (Left  : Real_Vector;
      Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length,
     Post   => "+"'Result'First = Left'First
       and then "+"'Result'Last = Left'Last
       and then (if Left'First = Right'First then
                   (for all J in Left'Range =>
                      "+"'Result (J) =
                        Left (J) + Right (J)));

   function "+"
     (Left  : Complex_Vector;
      Right : Real_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length,
     Post   => "+"'Result'First = Left'First
       and then "+"'Result'Last = Left'Last
       and then (if Left'First = Right'First then
                   (for all J in Left'Range =>
                      "+"'Result (J) =
                        Left (J) + Right (J)));

   function "-"
     (Left  : Real_Vector;
      Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length,
     Post   => "-"'Result'First = Left'First
       and then "-"'Result'Last = Left'Last
       and then (if Left'First = Right'First then
                   (for all J in Left'Range =>
                      "-"'Result (J) =
                        Left (J) - Right (J)));

   function "-"
     (Left  : Complex_Vector;
      Right : Real_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length,
     Post   => "-"'Result'First = Left'First
       and then "-"'Result'Last = Left'Last
       and then (if Left'First = Right'First then
                   (for all J in Left'Range =>
                      "-"'Result (J) =
                        Left (J) - Right (J)));

   function "*" (Left : Real_Vector; Right : Complex_Vector) return Complex
   with
     Global => null,
     Pre    => Left'Length = Right'Length;

   function "*" (Left : Complex_Vector; Right : Real_Vector) return Complex
   with
     Global => null,
     Pre    => Left'Length = Right'Length;

   --  Complex_Vector scaling operations

   function "*"
     (Left  : Complex;
      Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Post   => "*"'Result'First = Right'First
       and then "*"'Result'Last = Right'Last;

   function "*"
     (Left  : Complex_Vector;
      Right : Complex) return Complex_Vector
   with
     Global => null,
     Post   => "*"'Result'First = Left'First
       and then "*"'Result'Last = Left'Last;

   function "/"
     (Left  : Complex_Vector;
      Right : Complex) return Complex_Vector
   with
     Global => null,
     Pre    => Right.Re /= 0.0 or else Right.Im /= 0.0,
     Post   => "/"'Result'First = Left'First
       and then "/"'Result'Last = Left'Last;

   function "*"
     (Left  : Real'Base;
      Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Post   => "*"'Result'First = Right'First
       and then "*"'Result'Last = Right'Last
       and then (for all J in Right'Range =>
                   "*"'Result (J) = Left * Right (J));

   function "*"
     (Left  : Complex_Vector;
      Right : Real'Base) return Complex_Vector
   with
     Global => null,
     Post   => "*"'Result'First = Left'First
       and then "*"'Result'Last = Left'Last
       and then (for all J in Left'Range =>
                   "*"'Result (J) = Left (J) * Right);

   function "/"
     (Left  : Complex_Vector;
      Right : Real'Base) return Complex_Vector
   with
     Global => null,
     Pre    => Right /= 0.0,
     Post   => "/"'Result'First = Left'First
       and then "/"'Result'Last = Left'Last
       and then (for all J in Left'Range =>
                   "/"'Result (J) = Left (J) / Right);

   --  Other Complex_Vector operations

   function Unit_Vector
     (Index : Integer;
      Order : Positive;
      First : Integer := 1) return Complex_Vector
   with
     Global => null,
     Pre    => First <= Integer'Last - Order + 1
       and then Index in First .. First + (Order - 1),
     Post   => Unit_Vector'Result'First = First
       and then Unit_Vector'Result'Last = First + (Order - 1);

   --  Subprograms for Complex_Matrix types

   --  Complex_Matrix selection, conversion and composition operations

   function Re (X : Complex_Matrix) return Real_Matrix
   with
     Global => null,
     Post   => Re'Result'First (1) = X'First (1)
       and then Re'Result'Last (1) = X'Last (1)
       and then Re'Result'First (2) = X'First (2)
       and then Re'Result'Last (2) = X'Last (2)
       and then (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      Re'Result (J, K) = X (J, K).Re));

   function Im (X : Complex_Matrix) return Real_Matrix
   with
     Global => null,
     Post   => Im'Result'First (1) = X'First (1)
       and then Im'Result'Last (1) = X'Last (1)
       and then Im'Result'First (2) = X'First (2)
       and then Im'Result'Last (2) = X'Last (2)
       and then (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      Im'Result (J, K) = X (J, K).Im));

   procedure Set_Re (X : in out Complex_Matrix; Re : Real_Matrix)
   with
     Global => null,
     Pre    => X'Length (1) = Re'Length (1)
       and then X'Length (2) = Re'Length (2),
     Post   => (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      X (J, K).Im = X'Old (J, K).Im))
       and then (if X'First (1) = Re'First (1)
                   and then X'First (2) = Re'First (2)
                 then
                   (for all J in X'Range (1) =>
                      (for all K in X'Range (2) =>
                         X (J, K).Re = Re (J, K)))),
     Always_Terminates;

   procedure Set_Im (X : in out Complex_Matrix; Im : Real_Matrix)
   with
     Global => null,
     Pre    => X'Length (1) = Im'Length (1)
       and then X'Length (2) = Im'Length (2),
     Post   => (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      X (J, K).Re = X'Old (J, K).Re))
       and then (if X'First (1) = Im'First (1)
                   and then X'First (2) = Im'First (2)
                 then
                   (for all J in X'Range (1) =>
                      (for all K in X'Range (2) =>
                         X (J, K).Im = Im (J, K)))),
     Always_Terminates;

   function Compose_From_Cartesian (Re : Real_Matrix) return Complex_Matrix
   with
     Global => null,
     Post   => Compose_From_Cartesian'Result'First (1) = Re'First (1)
       and then Compose_From_Cartesian'Result'Last (1) = Re'Last (1)
       and then Compose_From_Cartesian'Result'First (2) = Re'First (2)
       and then Compose_From_Cartesian'Result'Last (2) = Re'Last (2)
       and then (for all J in Re'Range (1) =>
                   (for all K in Re'Range (2) =>
                      Compose_From_Cartesian'Result (J, K) =
                          (Re (J, K), 0.0)));

   function Compose_From_Cartesian
     (Re, Im : Real_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Re'Length (1) = Im'Length (1)
       and then Re'Length (2) = Im'Length (2),
     Post   => Compose_From_Cartesian'Result'First (1) = Re'First (1)
       and then Compose_From_Cartesian'Result'Last (1) = Re'Last (1)
       and then Compose_From_Cartesian'Result'First (2) = Re'First (2)
       and then Compose_From_Cartesian'Result'Last (2) = Re'Last (2)
       and then (if Re'First (1) = Im'First (1)
                   and then Re'First (2) = Im'First (2)
                 then
                   (for all J in Re'Range (1) =>
                      (for all K in Re'Range (2) =>
                         Compose_From_Cartesian'Result (J, K) =
                          (Re (J, K), Im (J, K)))));

   function Modulus (X : Complex_Matrix) return Real_Matrix
   with
     Global => null,
     Post   => Modulus'Result'First (1) = X'First (1)
       and then Modulus'Result'Last (1) = X'Last (1)
       and then Modulus'Result'First (2) = X'First (2)
       and then Modulus'Result'Last (2) = X'Last (2)
       and then (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      Modulus'Result (J, K) =
                        Modulus (X (J, K))));

   function "abs" (Right : Complex_Matrix) return Real_Matrix renames Modulus;

   function Argument (X : Complex_Matrix) return Real_Matrix
   with
     Global => null,
     Post   => Argument'Result'First (1) = X'First (1)
       and then Argument'Result'Last (1) = X'Last (1)
       and then Argument'Result'First (2) = X'First (2)
       and then Argument'Result'Last (2) = X'Last (2)
       and then (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      Argument'Result (J, K) =
                        Argument (X (J, K))));

   function Argument
     (X     : Complex_Matrix;
      Cycle : Real'Base) return Real_Matrix
   with
     Global => null,
     Pre    => Cycle > 0.0,
     Post   => Argument'Result'First (1) = X'First (1)
       and then Argument'Result'Last (1) = X'Last (1)
       and then Argument'Result'First (2) = X'First (2)
       and then Argument'Result'Last (2) = X'Last (2)
       and then (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      Argument'Result (J, K) =
                        Argument (X (J, K), Cycle)));

   function Compose_From_Polar
     (Modulus, Argument : Real_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Modulus'Length (1) = Argument'Length (1)
       and then Modulus'Length (2) = Argument'Length (2),
     Post   => Compose_From_Polar'Result'First (1) = Modulus'First (1)
       and then Compose_From_Polar'Result'Last (1) = Modulus'Last (1)
       and then Compose_From_Polar'Result'First (2) = Modulus'First (2)
       and then Compose_From_Polar'Result'Last (2) = Modulus'Last (2);

   function Compose_From_Polar
     (Modulus  : Real_Matrix;
      Argument : Real_Matrix;
      Cycle    : Real'Base) return Complex_Matrix
   with
     Global => null,
     Pre    => Modulus'Length (1) = Argument'Length (1)
       and then Modulus'Length (2) = Argument'Length (2)
       and then Cycle > 0.0,
     Post   => Compose_From_Polar'Result'First (1) = Modulus'First (1)
       and then Compose_From_Polar'Result'Last (1) = Modulus'Last (1)
       and then Compose_From_Polar'Result'First (2) = Modulus'First (2)
       and then Compose_From_Polar'Result'Last (2) = Modulus'Last (2);

   --  Complex_Matrix arithmetic operations

   function "+" (Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Post   => "+"'Result'First (1) = Right'First (1)
       and then "+"'Result'Last (1) = Right'Last (1)
       and then "+"'Result'First (2) = Right'First (2)
       and then "+"'Result'Last (2) = Right'Last (2)
       and then (for all J in Right'Range (1) =>
                   (for all K in Right'Range (2) =>
                      "+"'Result (J, K) = Right (J, K)));

   function "-" (Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Post   => "-"'Result'First (1) = Right'First (1)
       and then "-"'Result'Last (1) = Right'Last (1)
       and then "-"'Result'First (2) = Right'First (2)
       and then "-"'Result'Last (2) = Right'Last (2)
       and then (for all J in Right'Range (1) =>
                   (for all K in Right'Range (2) =>
                      "-"'Result (J, K) =
                           (-Right (J, K).Re, -Right (J, K).Im)));

   function Conjugate (X : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Post   => Conjugate'Result'First (1) = X'First (1)
       and then Conjugate'Result'Last (1) = X'Last (1)
       and then Conjugate'Result'First (2) = X'First (2)
       and then Conjugate'Result'Last (2) = X'Last (2)
       and then (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      Conjugate'Result (J, K) = (X (J, K).Re, -X (J, K).Im)));

   function Transpose (X : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Post   => Transpose'Result'First (1) = X'First (2)
       and then Transpose'Result'Last (1) = X'Last (2)
       and then Transpose'Result'First (2) = X'First (1)
       and then Transpose'Result'Last (2) = X'Last (1)
       and then (for all J in X'Range (1) =>
                   (for all K in X'Range (2) =>
                      Transpose'Result (K, J) = X (J, K)));

   function "+" (Left, Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Left'Length (1) = Right'Length (1)
       and then Left'Length (2) = Right'Length (2),
     Post   => "+"'Result'First (1) = Left'First (1)
       and then "+"'Result'Last (1) = Left'Last (1)
       and then "+"'Result'First (2) = Left'First (2)
       and then "+"'Result'Last (2) = Left'Last (2)
       and then (if Left'First (1) = Right'First (1)
                   and then Left'First (2) = Right'First (2)
                 then
                   (for all J in Left'Range (1) =>
                      (for all K in Left'Range (2) =>
                         "+"'Result (J, K) =
                           Left (J, K) + Right (J, K))));

   function "-" (Left, Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Left'Length (1) = Right'Length (1)
       and then Left'Length (2) = Right'Length (2),
     Post   => "-"'Result'First (1) = Left'First (1)
       and then "-"'Result'Last (1) = Left'Last (1)
       and then "-"'Result'First (2) = Left'First (2)
       and then "-"'Result'Last (2) = Left'Last (2)
       and then (if Left'First (1) = Right'First (1)
                   and then Left'First (2) = Right'First (2)
                 then
                   (for all J in Left'Range (1) =>
                      (for all K in Left'Range (2) =>
                         "-"'Result (J, K) =
                           Left (J, K) - Right (J, K))));

   function "*" (Left, Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Left'Length (2) = Right'Length (1),
     Post   => "*"'Result'First (1) = Left'First (1)
       and then "*"'Result'Last (1) = Left'Last (1)
       and then "*"'Result'First (2) = Right'First (2)
       and then "*"'Result'Last (2) = Right'Last (2);

   function "*" (Left, Right : Complex_Vector) return Complex_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Left'First
       and then "*"'Result'Last (1) = Left'Last
       and then "*"'Result'First (2) = Right'First
       and then "*"'Result'Last (2) = Right'Last;

   function "*"
     (Left  : Complex_Vector;
      Right : Complex_Matrix) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length (1),
     Post   => "*"'Result'First = Right'First (2)
       and then "*"'Result'Last = Right'Last (2);

   function "*"
     (Left  : Complex_Matrix;
      Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length (2) = Right'Length,
     Post   => "*"'Result'First = Left'First (1)
       and then "*"'Result'Last = Left'Last (1);

   --  Mixed Real_Matrix and Complex_Matrix arithmetic operations

   function "+"
     (Left  : Real_Matrix;
      Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Left'Length (1) = Right'Length (1)
       and then Left'Length (2) = Right'Length (2),
     Post   => "+"'Result'First (1) = Left'First (1)
       and then "+"'Result'Last (1) = Left'Last (1)
       and then "+"'Result'First (2) = Left'First (2)
       and then "+"'Result'Last (2) = Left'Last (2)
       and then (if Left'First (1) = Right'First (1)
                   and then Left'First (2) = Right'First (2)
                 then
                   (for all J in Left'Range (1) =>
                      (for all K in Left'Range (2) =>
                         "+"'Result (J, K) =
                           Left (J, K) + Right (J, K))));

   function "+"
     (Left  : Complex_Matrix;
      Right : Real_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Left'Length (1) = Right'Length (1)
       and then Left'Length (2) = Right'Length (2),
     Post   => "+"'Result'First (1) = Left'First (1)
       and then "+"'Result'Last (1) = Left'Last (1)
       and then "+"'Result'First (2) = Left'First (2)
       and then "+"'Result'Last (2) = Left'Last (2)
       and then (if Left'First (1) = Right'First (1)
                   and then Left'First (2) = Right'First (2)
                 then
                   (for all J in Left'Range (1) =>
                      (for all K in Left'Range (2) =>
                         "+"'Result (J, K) =
                           Left (J, K) + Right (J, K))));

   function "-"
     (Left  : Real_Matrix;
      Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Left'Length (1) = Right'Length (1)
       and then Left'Length (2) = Right'Length (2),
     Post   => "-"'Result'First (1) = Left'First (1)
       and then "-"'Result'Last (1) = Left'Last (1)
       and then "-"'Result'First (2) = Left'First (2)
       and then "-"'Result'Last (2) = Left'Last (2)
       and then (if Left'First (1) = Right'First (1)
                   and then Left'First (2) = Right'First (2)
                 then
                   (for all J in Left'Range (1) =>
                      (for all K in Left'Range (2) =>
                         "-"'Result (J, K) =
                           Left (J, K) - Right (J, K))));

   function "-"
     (Left  : Complex_Matrix;
      Right : Real_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Left'Length (1) = Right'Length (1)
       and then Left'Length (2) = Right'Length (2),
     Post   => "-"'Result'First (1) = Left'First (1)
       and then "-"'Result'Last (1) = Left'Last (1)
       and then "-"'Result'First (2) = Left'First (2)
       and then "-"'Result'Last (2) = Left'Last (2)
       and then (if Left'First (1) = Right'First (1)
                   and then Left'First (2) = Right'First (2)
                 then
                   (for all J in Left'Range (1) =>
                      (for all K in Left'Range (2) =>
                         "-"'Result (J, K) =
                           Left (J, K) - Right (J, K))));

   function "*"
     (Left  : Real_Matrix;
      Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Left'Length (2) = Right'Length (1),
     Post   => "*"'Result'First (1) = Left'First (1)
       and then "*"'Result'Last (1) = Left'Last (1)
       and then "*"'Result'First (2) = Right'First (2)
       and then "*"'Result'Last (2) = Right'Last (2);

   function "*"
     (Left  : Complex_Matrix;
      Right : Real_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => Left'Length (2) = Right'Length (1),
     Post   => "*"'Result'First (1) = Left'First (1)
       and then "*"'Result'Last (1) = Left'Last (1)
       and then "*"'Result'First (2) = Right'First (2)
       and then "*"'Result'Last (2) = Right'Last (2);

   function "*"
     (Left  : Real_Vector;
      Right : Complex_Vector) return Complex_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Left'First
       and then "*"'Result'Last (1) = Left'Last
       and then "*"'Result'First (2) = Right'First
       and then "*"'Result'Last (2) = Right'Last;

   function "*"
     (Left  : Complex_Vector;
      Right : Real_Vector) return Complex_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Left'First
       and then "*"'Result'Last (1) = Left'Last
       and then "*"'Result'First (2) = Right'First
       and then "*"'Result'Last (2) = Right'Last;

   function "*"
     (Left  : Real_Vector;
      Right : Complex_Matrix) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length (1),
     Post   => "*"'Result'First = Right'First (2)
       and then "*"'Result'Last = Right'Last (2);

   function "*"
     (Left  : Complex_Vector;
      Right : Real_Matrix) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length = Right'Length (1),
     Post   => "*"'Result'First = Right'First (2)
       and then "*"'Result'Last = Right'Last (2);

   function "*"
     (Left  : Real_Matrix;
      Right : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length (2) = Right'Length,
     Post   => "*"'Result'First = Left'First (1)
       and then "*"'Result'Last = Left'Last (1);

   function "*"
     (Left  : Complex_Matrix;
      Right : Real_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => Left'Length (2) = Right'Length,
     Post   => "*"'Result'First = Left'First (1)
       and then "*"'Result'Last = Left'Last (1);

   --  Complex_Matrix scaling operations

   function "*"
     (Left  : Complex;
      Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Right'First (1)
       and then "*"'Result'Last (1) = Right'Last (1)
       and then "*"'Result'First (2) = Right'First (2)
       and then "*"'Result'Last (2) = Right'Last (2);

   function "*"
     (Left  : Complex_Matrix;
      Right : Complex) return Complex_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Left'First (1)
       and then "*"'Result'Last (1) = Left'Last (1)
       and then "*"'Result'First (2) = Left'First (2)
       and then "*"'Result'Last (2) = Left'Last (2);

   function "/"
     (Left  : Complex_Matrix;
      Right : Complex) return Complex_Matrix
   with
     Global => null,
     Pre    => Right.Re /= 0.0 or else Right.Im /= 0.0,
     Post   => "/"'Result'First (1) = Left'First (1)
       and then "/"'Result'Last (1) = Left'Last (1)
       and then "/"'Result'First (2) = Left'First (2)
       and then "/"'Result'Last (2) = Left'Last (2);

   function "*"
     (Left  : Real'Base;
      Right : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Right'First (1)
       and then "*"'Result'Last (1) = Right'Last (1)
       and then "*"'Result'First (2) = Right'First (2)
       and then "*"'Result'Last (2) = Right'Last (2)
       and then (for all J in Right'Range (1) =>
                   (for all K in Right'Range (2) =>
                      "*"'Result (J, K) =
                        Left * Right (J, K)));

   function "*"
     (Left  : Complex_Matrix;
      Right : Real'Base) return Complex_Matrix
   with
     Global => null,
     Post   => "*"'Result'First (1) = Left'First (1)
       and then "*"'Result'Last (1) = Left'Last (1)
       and then "*"'Result'First (2) = Left'First (2)
       and then "*"'Result'Last (2) = Left'Last (2)
       and then (for all J in Left'Range (1) =>
                   (for all K in Left'Range (2) =>
                      "*"'Result (J, K) =
                        Left (J, K) * Right));

   function "/"
     (Left  : Complex_Matrix;
      Right : Real'Base) return Complex_Matrix
   with
     Global => null,
     Pre    => Right /= 0.0,
     Post   => "/"'Result'First (1) = Left'First (1)
       and then "/"'Result'Last (1) = Left'Last (1)
       and then "/"'Result'First (2) = Left'First (2)
       and then "/"'Result'Last (2) = Left'Last (2)
       and then (for all J in Left'Range (1) =>
                   (for all K in Left'Range (2) =>
                      "/"'Result (J, K) =
                        Left (J, K) / Right));

   --  Complex_Matrix inversion and related operations. Constraint_Error is
   --  also raised for a singular matrix; no precondition tells that.

   function Solve
     (A : Complex_Matrix;
      X : Complex_Vector) return Complex_Vector
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then A'Length (1) = X'Length,
     Post   => Solve'Result'First = A'First (2)
       and then Solve'Result'Last = A'Last (2);

   function Solve (A, X : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then A'Length (1) = X'Length (1),
     Post   => Solve'Result'First (1) = A'First (2)
       and then Solve'Result'Last (1) = A'Last (2)
       and then Solve'Result'First (2) = X'First (2)
       and then Solve'Result'Last (2) = X'Last (2);

   function Inverse (A : Complex_Matrix) return Complex_Matrix
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then A'Length (1) > 0,
     Post   => Inverse'Result'First (1) = A'First (2)
       and then Inverse'Result'Last (1) = A'Last (2)
       and then Inverse'Result'First (2) = A'First (1)
       and then Inverse'Result'Last (2) = A'Last (1);

   function Determinant (A : Complex_Matrix) return Complex
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2);

   --  Eigenvalues and vectors of a Hermitian matrix

   function Eigenvalues (A : Complex_Matrix) return Real_Vector
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then A = Conjugate (Transpose (A)),
     Post   => Eigenvalues'Result'First = A'First (1)
       and then Eigenvalues'Result'Last = A'Last (1)
       and then (for all J in A'Range (1) =>
                   (for all K in J .. A'Last (1) =>
                      Eigenvalues'Result (J) >= Eigenvalues'Result (K)));

   procedure Eigensystem
     (A       : Complex_Matrix;
      Values  : out Real_Vector;
      Vectors : out Complex_Matrix)
   with
     Global => null,
     Pre    => A'Length (1) = A'Length (2)
       and then A = Conjugate (Transpose (A))
       and then Values'Length = A'Length (1)
       and then Vectors'Length (1) = A'Length (1)
       and then Vectors'Length (2) = A'Length (1)
       and then Vectors'First (2) = Values'First,
     Post   => (for all J in Values'Range =>
                  (for all K in J .. Values'Last =>
                     Values (J) >= Values (K))),
     Always_Terminates;

   --  Other Complex_Matrix operations

   function Unit_Matrix
     (Order            : Positive;
      First_1, First_2 : Integer := 1) return Complex_Matrix
   with
     Global => null,
     Pre    => First_1 <= Integer'Last - Order + 1
       and then First_2 <= Integer'Last - Order + 1,
     Post   => Unit_Matrix'Result'First (1) = First_1
       and then Unit_Matrix'Result'Last (1) = First_1 + (Order - 1)
       and then Unit_Matrix'Result'First (2) = First_2
       and then Unit_Matrix'Result'Last (2) = First_2 + (Order - 1);

end Ada.Numerics.Generic_Complex_Arrays;
