------------------------------------------------------------------------------
--                                                                          --
--                         GNAT COMPILER COMPONENTS                         --
--                                                                          --
--                    S Y S T E M . P O W T E N _ F L T                     --
--                                                                          --
--                                 S p e c                                  --
--                                                                          --
--             Copyright (C) 2020-2026, Free Software Foundation, Inc.      --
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

--  This package provides tables of powers used for real conversions

package System.Powten_LFlt is
   pragma Pure;

   --  Long_Float has 32 bits on AVR. These are the tables of System.Powten_Flt.

   pragma Compile_Time_Error
     (Long_Float'Machine_Mantissa /= 24,
      "this compiler takes Long_Float for a 64-bit type on AVR");

   Maxpow_Exact : constant := 10;
   --  Largest power of five exactly representable with Long_Float. It is equal to
   --  floor (M * log 2 / log 5), where M is the size of the mantissa (24).
   --  It also works for any number of the form 5*(2**N) and in particular 10.

   Maxpow : constant := Maxpow_Exact * 2;
   --  Largest power of five exactly representable with double Long_Float

   Powfive : constant array (0 .. Maxpow, 1 .. 2) of Long_Float :=
     [00 => [5.0**00, 0.0],
      01 => [5.0**01, 0.0],
      02 => [5.0**02, 0.0],
      03 => [5.0**03, 0.0],
      04 => [5.0**04, 0.0],
      05 => [5.0**05, 0.0],
      06 => [5.0**06, 0.0],
      07 => [5.0**07, 0.0],
      08 => [5.0**08, 0.0],
      09 => [5.0**09, 0.0],
      10 => [5.0**10, 0.0],
      11 => [5.0**11, 5.0**11 - Long_Float'Machine (5.0**11)],
      12 => [5.0**12, 5.0**12 - Long_Float'Machine (5.0**12)],
      13 => [5.0**13, 5.0**13 - Long_Float'Machine (5.0**13)],
      14 => [5.0**14, 5.0**14 - Long_Float'Machine (5.0**14)],
      15 => [5.0**15, 5.0**15 - Long_Float'Machine (5.0**15)],
      16 => [5.0**16, 5.0**16 - Long_Float'Machine (5.0**16)],
      17 => [5.0**17, 5.0**17 - Long_Float'Machine (5.0**17)],
      18 => [5.0**18, 5.0**18 - Long_Float'Machine (5.0**18)],
      19 => [5.0**19, 5.0**19 - Long_Float'Machine (5.0**19)],
      20 => [5.0**20, 5.0**20 - Long_Float'Machine (5.0**20)]];

   Powfive_100 : constant array (1 .. 2) of Long_Float := [others => 0.0];
   Powfive_200 : constant array (1 .. 2) of Long_Float := [others => 0.0];
   Powfive_300 : constant array (1 .. 2) of Long_Float := [others => 0.0];
   --  Not used for a mantissa of 24 bits, but System.Val_LFlt names them

   Powten : constant array (0 .. Maxpow, 1 .. 2) of Long_Float :=
     [00 => [1.0E+00, 0.0],
      01 => [1.0E+01, 0.0],
      02 => [1.0E+02, 0.0],
      03 => [1.0E+03, 0.0],
      04 => [1.0E+04, 0.0],
      05 => [1.0E+05, 0.0],
      06 => [1.0E+06, 0.0],
      07 => [1.0E+07, 0.0],
      08 => [1.0E+08, 0.0],
      09 => [1.0E+09, 0.0],
      10 => [1.0E+10, 0.0],
      11 => [1.0E+11, 1.0E+11 - Long_Float'Machine (1.0E+11)],
      12 => [1.0E+12, 1.0E+12 - Long_Float'Machine (1.0E+12)],
      13 => [1.0E+13, 1.0E+13 - Long_Float'Machine (1.0E+13)],
      14 => [1.0E+14, 1.0E+14 - Long_Float'Machine (1.0E+14)],
      15 => [1.0E+15, 1.0E+15 - Long_Float'Machine (1.0E+15)],
      16 => [1.0E+16, 1.0E+16 - Long_Float'Machine (1.0E+16)],
      17 => [1.0E+17, 1.0E+17 - Long_Float'Machine (1.0E+17)],
      18 => [1.0E+18, 1.0E+18 - Long_Float'Machine (1.0E+18)],
      19 => [1.0E+19, 1.0E+19 - Long_Float'Machine (1.0E+19)],
      20 => [1.0E+20, 1.0E+20 - Long_Float'Machine (1.0E+20)]];

end System.Powten_LFlt;
