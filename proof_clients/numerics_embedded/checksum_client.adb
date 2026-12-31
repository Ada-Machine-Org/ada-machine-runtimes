--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with GNAT.SHA256;

package body Checksum_Client with
  SPARK_Mode
is
   -----------------
   -- Checksum_Of --
   -----------------

   function Checksum_Of (Data : Payload) return Unsigned_32 is
      C : CRC32;
   begin
      Initialize (C);
      Update (C, Data);
      return Get_Value (C);
   end Checksum_Of;

   ------------------
   -- In_Two_Parts --
   ------------------

   procedure In_Two_Parts (Data : Payload; Result : out Unsigned_32) is
      C : CRC32;
   begin
      Initialize (C);
      Prove_Parts (C, Data, 8);
      Update (C, Data (1 .. 8));
      Update (C, Data (9 .. 16));
      Result := Get_Value (C);
   end In_Two_Parts;

   -------------
   -- Nothing --
   -------------

   function Nothing return Unsigned_32 is
      C : CRC32;
   begin
      Initialize (C);
      Update (C, "");
      return Get_Value (C);
   end Nothing;

   ----------
   -- Make --
   ----------

   function Make (Data : Payload) return Message is
     ((Data => Data, Checksum => Checksum_Of (Data)));

   -----------------
   -- First_Digit --
   -----------------

   function First_Digit (Text : String) return Natural is
      Digest : constant GNAT.SHA256.Message_Digest :=
        GNAT.SHA256.Digest (Text);
   begin
      return
        (case Digest (1) is
            when '0' .. '9' => Character'Pos (Digest (1)) - 48,
            when 'a' .. 'f' => Character'Pos (Digest (1)) - 87,
            when others     => 16);
   end First_Digit;

end Checksum_Client;
