--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Sync_Values: the arithmetic of System.Sync_Library

pragma Restrictions (No_Elaboration_Code);

with Interfaces;

package System.Sync_Values with SPARK_Mode is
   pragma Pure;

   subtype U8 is Interfaces.Unsigned_8;
   subtype U16 is Interfaces.Unsigned_16;
   subtype U32 is Interfaces.Unsigned_32;
   subtype U64 is Interfaces.Unsigned_64;

   use type U8;
   use type U16;
   use type U32;

   function Extend (V : U8) return U32 is
     (if V >= 16#80# then 16#FFFF_FF00# or U32 (V)
      else U32 (V))
     with Post => (Extend'Result and 16#FF#) = U32 (V)
       and then (Extend'Result / 256 = (if V >= 16#80# then 16#FF_FFFF#
                                        else 0));

   function Extend (V : U16) return U32 is
     (if V >= 16#8000# then 16#FFFF_0000# or U32 (V)
      else U32 (V))
     with Post => (Extend'Result and 16#FFFF#) = U32 (V)
       and then (Extend'Result / 2 ** 16 = (if V >= 16#8000# then 16#FFFF#
                                            else 0));

   function Extend (V : U32) return U32 is (V);

   generic
      type Word is mod <>;
   function Second (Old, Value : Word) return Word;
   function Second (Old, Value : Word) return Word is (Value);

   generic
      type Word is mod <>;
   function Nand (Old, Value : Word) return Word;
   function Nand (Old, Value : Word) return Word is (not (Old and Value));

end System.Sync_Values;
