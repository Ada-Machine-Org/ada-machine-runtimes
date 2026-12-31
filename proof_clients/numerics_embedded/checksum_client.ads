--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  What an application can prove about messages with a checksum or a digest

with Ada.Streams; use Ada.Streams;
with GNAT.CRC32;  use GNAT.CRC32;
with Interfaces;  use Interfaces;

package Checksum_Client with
  SPARK_Mode
is
   use type GNAT.CRC32.CRC32;

   subtype Payload is Stream_Element_Array (1 .. 16);

   type Message is record
      Data     : Payload;
      Checksum : Unsigned_32;
   end record;

   function Checksum_Of (Data : Payload) return Unsigned_32 with
     Post =>
       (Static =>
          CRC32 (Checksum_Of'Result) =
            (Updated (16#FFFF_FFFF#, Data, Data'Last) xor 16#FFFF_FFFF#));

   function Is_Valid (M : Message) return Boolean is
     (M.Checksum = Checksum_Of (M.Data));

   function Make (Data : Payload) return Message with
     Post => Is_Valid (Make'Result) and then Make'Result.Data = Data;

   procedure In_Two_Parts (Data : Payload; Result : out Unsigned_32) with
     Post => Result = Checksum_Of (Data);
   --  The same checksum for data that arrives in two halves

   function Nothing return Unsigned_32 with
     Post => Nothing'Result = 0;

   function First_Digit (Text : String) return Natural with
     Pre  => Text'Length < 1000,
     Post => First_Digit'Result <= 15;
   --  The value of the first hexadecimal digit of the SHA-256 of Text

end Checksum_Client;
