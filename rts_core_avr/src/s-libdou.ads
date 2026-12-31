--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Libm_Double for AVR: the functions of avr-libc (for GNAT-LLVM they
--  are in rts_llvm_builtins/avr), written in assembler for Long_Float, which
--  has 32 bits here. avr-libc has no inverse hyperbolic functions; those are
--  in the body.

package System.Libm_Double is
   pragma Pure;

   function Acos (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "acos";
   function Asin (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "asin";
   function Atan (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "atan";
   function Atan2 (Y, X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "atan2";
   function Cosh (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "cosh";
   function Exp (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "exp";
   function Log (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "log";
   function Pow (Left, Right : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "pow";
   function Sinh (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "sinh";
   function Sqrt (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "sqrt";
   function Tan (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "tan";
   function Tanh (X : Long_Float) return Long_Float
     with Import, Convention => C, External_Name => "tanh";

   function Cos (X : Long_Float) return Long_Float;
   function Sin (X : Long_Float) return Long_Float;
   --  Not outside of -1.0 .. 1.0, as Ada wants it. For some arguments near a
   --  multiple of Pi / 2, avr-libc returns the next number, 1.0000001.

   function Acosh (X : Long_Float) return Long_Float
     with Export, Convention => C, External_Name => "acosh";
   function Asinh (X : Long_Float) return Long_Float
     with Export, Convention => C, External_Name => "asinh";
   function Atanh (X : Long_Float) return Long_Float
     with Export, Convention => C, External_Name => "atanh";

end System.Libm_Double;
