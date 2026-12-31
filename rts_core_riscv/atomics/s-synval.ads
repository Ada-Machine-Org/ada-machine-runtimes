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

   generic
      type Word is mod <>;
   function Second (Old, Value : Word) return Word;
   function Second (Old, Value : Word) return Word is (Value);

   generic
      type Word is mod <>;
   function Nand (Old, Value : Word) return Word;
   function Nand (Old, Value : Word) return Word is (not (Old and Value));

end System.Sync_Values;
