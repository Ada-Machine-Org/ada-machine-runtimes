--  Checks of the postconditions of the elementary functions of one type

generic
   type Real is digits <>;
   Name  : String;
   Count : Positive;
   --  The number of random arguments of each function

   with function Sqrt (X : Real'Base) return Real'Base;
   with function Log (X : Real'Base) return Real'Base;
   with function Exp (X : Real'Base) return Real'Base;
   with function "**" (Left, Right : Real'Base) return Real'Base;
   with function Sin (X : Real'Base) return Real'Base;
   with function Cos (X : Real'Base) return Real'Base;
   with function Tan (X : Real'Base) return Real'Base;
   with function Sin (X, Cycle : Real'Base) return Real'Base;
   with function Cos (X, Cycle : Real'Base) return Real'Base;
   with function Tan (X, Cycle : Real'Base) return Real'Base;
   with function Arcsin (X : Real'Base) return Real'Base;
   with function Arccos (X : Real'Base) return Real'Base;
   with function Arctan (Y, X, Cycle : Real'Base) return Real'Base;
   with function Sinh (X : Real'Base) return Real'Base;
   with function Cosh (X : Real'Base) return Real'Base;
   with function Tanh (X : Real'Base) return Real'Base;
   with function Arcsinh (X : Real'Base) return Real'Base;
   with function Arccosh (X : Real'Base) return Real'Base;
   with function Arctanh (X : Real'Base) return Real'Base;
package Function_Contracts is

   procedure Run;

end Function_Contracts;
