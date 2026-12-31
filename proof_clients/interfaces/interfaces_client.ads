--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  Interfaces_Client: what an application can prove with the contracts of
--  Interfaces.C, Interfaces.C.Strings, System.Byte_Swapping and
--  System.Address_To_Access_Conversions. For any profile.

with Interfaces;           use Interfaces;
with Interfaces.C;         use Interfaces.C;
with Interfaces.C.Strings; use Interfaces.C.Strings;
with System;

package Interfaces_Client with SPARK_Mode is

   function Plain (Text : String) return Boolean is
     (for all C of Text => C /= ASCII.NUL);

   procedure Swap (A : Unsigned_16; B : Unsigned_32; C : Unsigned_64);

   procedure Access_Object (Where : System.Address; Value : out Integer);

   procedure Convert (Text : String; Index : size_t);

   procedure Convert_Back (Item : char_array);

   procedure Copy (Text : String) with
     Global => (Input => C_Memory),
     Pre    => Text'Length <= 1_000;

   procedure Copy_Array (Item : char_array) with
     Global => (Input => C_Memory),
     Pre    => Item'First = 0 and then Item'Last <= 1_000;

   procedure Read (Item : chars_ptr) with
     Global => (Input => C_Memory);

   procedure Overwrite (Text : String) with
     Global => (In_Out => C_Memory),
     Pre    => Text'Length in 10 .. 1_000 and then Plain (Text);

end Interfaces_Client;
