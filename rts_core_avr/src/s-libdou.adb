--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with System.Libm_Single;

package body System.Libm_Double is

   function Acosh (X : Long_Float) return Long_Float is
     (Long_Float (Libm_Single.Acosh (Float (X))));

   function Asinh (X : Long_Float) return Long_Float is
     (Long_Float (Libm_Single.Asinh (Float (X))));

   function Atanh (X : Long_Float) return Long_Float is
     (Long_Float (Libm_Single.Atanh (Float (X))));

   function Cos (X : Long_Float) return Long_Float is
     (Long_Float (Libm_Single.Cos (Float (X))));

   function Sin (X : Long_Float) return Long_Float is
     (Long_Float (Libm_Single.Sin (Float (X))));

end System.Libm_Double;
