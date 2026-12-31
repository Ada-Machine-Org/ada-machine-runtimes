------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--   A D A . N U M E R I C S . G E N E R I C _ C O M P L E X _ T Y P E S    --
--                                                                          --
--                                 S p e c                                  --
--                                                                          --
--          Copyright (C) 1992-2026, Free Software Foundation, Inc.         --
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

package Ada.Numerics.Generic_Complex_Types is
   pragma Pure;

   --  The contracts are for analysis only. They are not executed, and the
   --  exceptions of the Reference Manual are raised as before. A component is
   --  given where it cannot overflow for any actual of Real; without a value,
   --  it can be an infinity.

   pragma Assertion_Policy (Pre => Ignore, Post => Ignore);

   type Complex is record
      Re, Im : Real'Base;
   end record;

   pragma Complex_Representation (Complex);

   type Imaginary is private
   with Preelaborable_Initialization;

   i : constant Imaginary;
   j : constant Imaginary;

   function Re (X : Complex)   return Real'Base
   with
     Global => null,
     Post   => Re'Result = X.Re;

   function Im (X : Complex)   return Real'Base
   with
     Global => null,
     Post   => Im'Result = X.Im;

   function Im (X : Imaginary) return Real'Base;

   procedure Set_Re (X : in out Complex; Re : Real'Base)
   with
     Global => null,
     Post   => X.Re = Re and then X.Im = X.Im'Old,
     Always_Terminates;

   procedure Set_Im (X : in out Complex; Im : Real'Base)
   with
     Global => null,
     Post   => X.Im = Im and then X.Re = X.Re'Old,
     Always_Terminates;

   procedure Set_Im (X : out Imaginary;  Im : Real'Base)
   with
     Global => null,
     Post   => Ada.Numerics.Generic_Complex_Types.Im (X) = Im,
     Always_Terminates;

   function Compose_From_Cartesian (Re, Im : Real'Base) return Complex
   with
     Global => null,
     Post   => Compose_From_Cartesian'Result.Re = Re
       and then Compose_From_Cartesian'Result.Im = Im;

   function Compose_From_Cartesian (Re     : Real'Base) return Complex
   with
     Global => null,
     Post   => Compose_From_Cartesian'Result.Re = Re
       and then Compose_From_Cartesian'Result.Im = 0.0;

   function Compose_From_Cartesian (Im     : Imaginary) return Complex
   with
     Global => null,
     Post   => Compose_From_Cartesian'Result.Re = 0.0
       and then Compose_From_Cartesian'Result.Im =
                  Ada.Numerics.Generic_Complex_Types.Im (Im);

   function Modulus (X     : Complex) return Real'Base
   with
     Global => null,
     Post   => Modulus'Result >= 0.0
       and then (if X.Re = 0.0 then Modulus'Result = abs X.Im)
       and then (if X.Im = 0.0 then Modulus'Result = abs X.Re);

   function "abs"   (Right : Complex) return Real'Base renames Modulus;

   function Argument (X : Complex)                    return Real'Base
   with
     Global => null,
     Post   => Argument'Result in -Pi .. Pi
       and then (if X.Im > 0.0 then Argument'Result >= 0.0)
       and then (if X.Im < 0.0 then Argument'Result <= 0.0)
       and then (if X.Re >= 0.0
                 then Argument'Result in -Pi / 2.0 .. Pi / 2.0)
       and then (if X.Re >= 0.0 and then X.Im = 0.0
                 then Argument'Result = 0.0);

   function Argument (X : Complex; Cycle : Real'Base) return Real'Base
   with
     Global => null,
     Pre    => Cycle > 0.0,
     Post   => (if X.Im > 0.0 then Argument'Result >= 0.0)
       and then (if X.Im < 0.0 then Argument'Result <= 0.0)
       and then (if X.Re >= 0.0 and then X.Im = 0.0
                 then Argument'Result = 0.0)
       and then (if Cycle in 1.0E-30 .. 1.0E30
                 then abs Argument'Result
                   <= Cycle * (0.5 + Real'Base'Model_Epsilon))
       and then (if Cycle in 1.0 | 2.0 | 24.0 | 60.0 | 100.0 | 360.0 | 400.0
                 then abs Argument'Result <= Cycle / 2.0
                   and then
                     (if X.Re >= 0.0
                      then abs Argument'Result <= Cycle / 4.0));

   function Compose_From_Polar (
     Modulus, Argument : Real'Base)
     return Complex;

   function Compose_From_Polar (
     Modulus, Argument, Cycle : Real'Base)
     return Complex;

   function "+"       (Right : Complex) return Complex
   with
     Global => null,
     Post   => "+"'Result.Re = Right.Re
       and then "+"'Result.Im = Right.Im;

   function "-"       (Right : Complex) return Complex
   with
     Global => null,
     Post   => "-"'Result.Re = -Right.Re
       and then "-"'Result.Im = -Right.Im;

   function Conjugate (X     : Complex) return Complex
   with
     Global => null,
     Post   => Conjugate'Result.Re = X.Re
       and then Conjugate'Result.Im = -X.Im;

   function "+"       (Left, Right : Complex) return Complex
   with
     Global => null,
     Post   => (if abs Left.Re <= Real'Base'Last / 2.0
                   and then abs Right.Re <= Real'Base'Last / 2.0
                 then "+"'Result.Re = Left.Re + Right.Re)
       and then (if abs Left.Im <= Real'Base'Last / 2.0
                   and then abs Right.Im <= Real'Base'Last / 2.0
                 then "+"'Result.Im = Left.Im + Right.Im);

   function "-"       (Left, Right : Complex) return Complex
   with
     Global => null,
     Post   => (if abs Left.Re <= Real'Base'Last / 2.0
                   and then abs Right.Re <= Real'Base'Last / 2.0
                 then "-"'Result.Re = Left.Re - Right.Re)
       and then (if abs Left.Im <= Real'Base'Last / 2.0
                   and then abs Right.Im <= Real'Base'Last / 2.0
                 then "-"'Result.Im = Left.Im - Right.Im);

   function "*"       (Left, Right : Complex) return Complex;
   function "/"       (Left, Right : Complex) return Complex
   with
     Global => null,
     Pre    => Right.Re /= 0.0 or else Right.Im /= 0.0;

   function "**"      (Left : Complex; Right : Integer) return Complex;

   function "+"       (Right : Imaginary) return Imaginary;
   function "-"       (Right : Imaginary) return Imaginary;
   function Conjugate (X     : Imaginary) return Imaginary renames "-";
   function "abs"     (Right : Imaginary) return Real'Base;

   function "+"       (Left, Right : Imaginary) return Imaginary;
   function "-"       (Left, Right : Imaginary) return Imaginary;
   function "*"       (Left, Right : Imaginary) return Real'Base;
   function "/"       (Left, Right : Imaginary) return Real'Base;

   function "**"      (Left : Imaginary; Right : Integer) return Complex;

   function "<"       (Left, Right : Imaginary) return Boolean;
   function "<="      (Left, Right : Imaginary) return Boolean;
   function ">"       (Left, Right : Imaginary) return Boolean;
   function ">="      (Left, Right : Imaginary) return Boolean;

   function "+"       (Left : Complex;   Right : Real'Base) return Complex
   with
     Global => null,
     Post   => (if abs Left.Re <= Real'Base'Last / 2.0
                   and then abs Right <= Real'Base'Last / 2.0
                 then "+"'Result.Re = Left.Re + Right)
       and then "+"'Result.Im = Left.Im;

   function "+"       (Left : Real'Base; Right : Complex)   return Complex
   with
     Global => null,
     Post   => (if abs Left <= Real'Base'Last / 2.0
                   and then abs Right.Re <= Real'Base'Last / 2.0
                 then "+"'Result.Re = Left + Right.Re)
       and then "+"'Result.Im = Right.Im;

   function "-"       (Left : Complex;   Right : Real'Base) return Complex
   with
     Global => null,
     Post   => (if abs Left.Re <= Real'Base'Last / 2.0
                   and then abs Right <= Real'Base'Last / 2.0
                 then "-"'Result.Re = Left.Re - Right)
       and then "-"'Result.Im = Left.Im;

   function "-"       (Left : Real'Base; Right : Complex)   return Complex
   with
     Global => null,
     Post   => (if abs Left <= Real'Base'Last / 2.0
                   and then abs Right.Re <= Real'Base'Last / 2.0
                 then "-"'Result.Re = Left - Right.Re)
       and then "-"'Result.Im = -Right.Im;

   function "*"       (Left : Complex;   Right : Real'Base) return Complex
   with
     Global => null,
     Post   => (if abs Left.Re <= 1.0E15
                   and then abs Right <= 1.0E15
                 then "*"'Result.Re = Left.Re * Right)
       and then (if abs Left.Im <= 1.0E15
                   and then abs Right <= 1.0E15
                 then "*"'Result.Im = Left.Im * Right);

   function "*"       (Left : Real'Base; Right : Complex)   return Complex
   with
     Global => null,
     Post   => (if abs Left <= 1.0E15
                   and then abs Right.Re <= 1.0E15
                 then "*"'Result.Re = Left * Right.Re)
       and then (if abs Left <= 1.0E15
                   and then abs Right.Im <= 1.0E15
                 then "*"'Result.Im = Left * Right.Im);

   function "/"       (Left : Complex;   Right : Real'Base) return Complex
   with
     Global => null,
     Pre    => Right /= 0.0,
     Post   => (if abs Left.Re <= 1.0E15
                   and then abs Right >= 1.0E-15
                 then "/"'Result.Re = Left.Re / Right)
       and then (if abs Left.Im <= 1.0E15
                   and then abs Right >= 1.0E-15
                 then "/"'Result.Im = Left.Im / Right);

   function "/"       (Left : Real'Base; Right : Complex)   return Complex
   with
     Global => null,
     Pre    => Right.Re /= 0.0 or else Right.Im /= 0.0;

   function "+"       (Left : Complex;   Right : Imaginary) return Complex;
   function "+"       (Left : Imaginary; Right : Complex)   return Complex;
   function "-"       (Left : Complex;   Right : Imaginary) return Complex;
   function "-"       (Left : Imaginary; Right : Complex)   return Complex;
   function "*"       (Left : Complex;   Right : Imaginary) return Complex;
   function "*"       (Left : Imaginary; Right : Complex)   return Complex;
   function "/"       (Left : Complex;   Right : Imaginary) return Complex;
   function "/"       (Left : Imaginary; Right : Complex)   return Complex;

   function "+"       (Left : Imaginary; Right : Real'Base) return Complex;
   function "+"       (Left : Real'Base; Right : Imaginary) return Complex;
   function "-"       (Left : Imaginary; Right : Real'Base) return Complex;
   function "-"       (Left : Real'Base; Right : Imaginary) return Complex;

   function "*"       (Left : Imaginary; Right : Real'Base) return Imaginary;
   function "*"       (Left : Real'Base; Right : Imaginary) return Imaginary;
   function "/"       (Left : Imaginary; Right : Real'Base) return Imaginary;
   function "/"       (Left : Real'Base; Right : Imaginary) return Imaginary;

private
   type Imaginary is new Real'Base;

   i : constant Imaginary := 1.0;
   j : constant Imaginary := 1.0;

   pragma Inline ("+");
   pragma Inline ("-");
   pragma Inline ("*");
   pragma Inline ("<");
   pragma Inline ("<=");
   pragma Inline (">");
   pragma Inline (">=");
   pragma Inline ("abs");
   pragma Inline (Compose_From_Cartesian);
   pragma Inline (Conjugate);
   pragma Inline (Im);
   pragma Inline (Re);
   pragma Inline (Set_Im);
   pragma Inline (Set_Re);

end Ada.Numerics.Generic_Complex_Types;
