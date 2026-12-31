--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Libm_Single for AVR: the functions of avr-libc (for GNAT-LLVM they
--  are in rts_llvm_builtins/avr), written in assembler for Float, which has
--  32 bits here. avr-libc has no inverse hyperbolic functions; those are in
--  the body.

package System.Libm_Single is
   pragma Pure;

   function Acos (X : Float) return Float
     with Import, Convention => C, External_Name => "acosf";
   function Asin (X : Float) return Float
     with Import, Convention => C, External_Name => "asinf";
   function Atan (X : Float) return Float
     with Import, Convention => C, External_Name => "atanf";
   function Atan2 (Y, X : Float) return Float
     with Import, Convention => C, External_Name => "atan2f";
   function Cosh (X : Float) return Float
     with Import, Convention => C, External_Name => "coshf";
   function Exp (X : Float) return Float
     with Import, Convention => C, External_Name => "expf";
   function Log (X : Float) return Float
     with Import, Convention => C, External_Name => "logf";
   function Pow (Left, Right : Float) return Float
     with Import, Convention => C, External_Name => "powf";
   function Sinh (X : Float) return Float
     with Import, Convention => C, External_Name => "sinhf";
   function Sqrt (X : Float) return Float
     with Import, Convention => C, External_Name => "sqrtf";
   function Tan (X : Float) return Float
     with Import, Convention => C, External_Name => "tanf";
   function Tanh (X : Float) return Float
     with Import, Convention => C, External_Name => "tanhf";

   function Cos (X : Float) return Float;
   function Sin (X : Float) return Float;
   --  Not outside of -1.0 .. 1.0, as Ada wants it. For some arguments near a
   --  multiple of Pi / 2, avr-libc returns the next number, 1.0000001.

   function Acosh (X : Float) return Float
     with Export, Convention => C, External_Name => "acoshf";
   function Asinh (X : Float) return Float
     with Export, Convention => C, External_Name => "asinhf";
   function Atanh (X : Float) return Float
     with Export, Convention => C, External_Name => "atanhf";

end System.Libm_Single;
