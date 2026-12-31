--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Sync_Extension: how a function returns a value of 8 or 16 bits to
--  code from GCC: with zeros in the upper bits.
--  The other compiler has its own version of this file.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;

package System.Sync_Extension with SPARK_Mode is
   pragma Pure;

   subtype U8 is Interfaces.Unsigned_8;
   subtype U16 is Interfaces.Unsigned_16;
   subtype U32 is Interfaces.Unsigned_32;

   function Extend (V : U8) return U32 is (U32 (V));

   function Extend (V : U16) return U32 is (U32 (V));

   function Extend (V : U32) return U32 is (V);

end System.Sync_Extension;
