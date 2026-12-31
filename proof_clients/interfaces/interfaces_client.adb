--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with System.Address_To_Access_Conversions;
pragma Warnings (Off, "*internal GNAT unit");
pragma Warnings (Off, "*non-portable*");
with System.Byte_Swapping; use System.Byte_Swapping;
pragma Warnings (On, "*non-portable*");
pragma Warnings (On, "*internal GNAT unit");

package body Interfaces_Client with SPARK_Mode is

   package Conversions is new System.Address_To_Access_Conversions (Integer);

   ----------
   -- Swap --
   ----------

   procedure Swap (A : Unsigned_16; B : Unsigned_32; C : Unsigned_64) is
   begin
      pragma Assert (Bswap_16 (16#1234#) = 16#3412#);
      pragma Assert (Bswap_16 (A) = Rotate_Left (A, 8));
      pragma Assert (Bswap_16 (Bswap_16 (A)) = A);
      pragma Assert (Bswap_32 (16#1234_5678#) = 16#7856_3412#);
      pragma Assert ((Bswap_32 (B) and 16#FF#) = Shift_Right (B, 24));
      pragma Assert (Bswap_32 (Bswap_32 (B)) = B);
      pragma Assert (Bswap_64 (1) = 2 ** 56);
      pragma Assert (Bswap_64 (Bswap_64 (C)) = C);
   end Swap;

   -------------------
   -- Access_Object --
   -------------------

   procedure Access_Object (Where : System.Address; Value : out Integer) is
      use type System.Address;
      use type Conversions.Object_Pointer;

      P : constant Conversions.Object_Pointer :=
        Conversions.To_Pointer (Where);
   begin
      if Where = System.Null_Address then
         pragma Assert (P = null);
         Value := 0;
      else
         pragma Assert (P /= null);
         Value := P.all;
      end if;
   end Access_Object;

   -------------
   -- Convert --
   -------------

   procedure Convert (Text : String; Index : size_t) is
      C : constant char_array := To_C (Text);
   begin
      pragma Assert (C'First = 0);
      pragma Assert (C'Last = Text'Length);
      pragma Assert (C (C'Last) = nul);
      pragma Assert (Is_Nul_Terminated (C));
      if Index < C'Last then
         pragma Assert
           (C (Index) = To_C (Text (Text'First + Integer (Index))));
      end if;
      if (for all D of Text => D in 'a' .. 'z') then
         pragma Assert
           (for all J in C'Range =>
              (if J < C'Last then C (J) in 'a' .. 'z'));
      end if;
   end Convert;

   ------------------
   -- Convert_Back --
   ------------------

   procedure Convert_Back (Item : char_array) is
   begin
      if Item'Length <= 10 then
         declare
            Text : constant String := To_Ada (Item, Trim_Nul => False);
         begin
            pragma Assert (Text'Length = Item'Length);
         end;
      end if;
   end Convert_Back;

   ----------
   -- Copy --
   ----------

   procedure Copy (Text : String) is
      P : constant chars_ptr := New_String (Text);
   begin
      pragma Assert (P /= Null_Ptr);
      pragma Assert (Strlen (P) <= Text'Length);
      declare
         Same : constant String := Value (P);
      begin
         pragma Assert (Same'First = 1);
         pragma Assert (Same'Last <= Text'Length);
         pragma Assert (Plain (Same));
         if Plain (Text) then
            pragma Assert (Same = Text);
         end if;
      end;
   end Copy;

   ----------------
   -- Copy_Array --
   ----------------

   procedure Copy_Array (Item : char_array) is
      P : constant chars_ptr := New_Char_Array (Item);
   begin
      if (for all C of Item => C /= nul) then
         pragma Assert (Strlen (P) = Item'Length);
         declare
            Same : constant char_array := Value (P);
         begin
            pragma Assert (Same'Last = Item'Length);
            pragma Assert (Same (Same'Last) = nul);
            pragma Assert (for all J in Item'Range => Same (J) = Item (J));
         end;
      else
         pragma Assert (Strlen (P) = C_Length_Ghost (Item));
      end if;
   end Copy_Array;

   ----------
   -- Read --
   ----------

   procedure Read (Item : chars_ptr) is
   begin
      if Item = Null_Ptr then
         return;
      end if;
      declare
         Start : constant String := Value (Item, 20);
         Bytes : constant char_array := Value (Item, 20);
      begin
         pragma Assert (Start'First = 1 and then Start'Last <= 20);
         pragma Assert (Plain (Start));
         pragma Assert (Bytes'First = 0 and then Bytes'Last <= 19);
         pragma Assert (if Start'Last < 20 then Strlen (Item) = Start'Length);
         pragma Assert
           (if Start'Last < 20 then Bytes (Bytes'Last) = nul);
      end;
      declare
         Room  : constant size_t := Strlen (Item) + 1;
         Bytes : constant char_array := Value (Item);
      begin
         pragma Assert (Room > Strlen (Item));
         pragma Assert (Bytes'Length = Room);
      end;
      if Strlen (Item) <= 100 then
         declare
            Text : constant String := Value (Item);
         begin
            pragma Assert (Text'Length = Strlen (Item));
            pragma Assert (Plain (Text));
         end;
      end if;
   end Read;

   ---------------
   -- Overwrite --
   ---------------

   procedure Overwrite (Text : String) is
      P : constant chars_ptr := New_String (Text);
   begin
      Update (P, Offset => 2, Str => "xyz");
      pragma Assert (Strlen (P) = Text'Length);
      declare
         Now : constant String := Value (P);
      begin
         pragma Assert (Now (3) = 'x');
         pragma Assert (Now (1) = Text (Text'First));
         pragma Assert (Now (6) = Text (Text'First + 5));
      end;
      Update (P, Offset => 4, Chars => (1 => nul));
      pragma Assert (Strlen (P) = 4);
   end Overwrite;

end Interfaces_Client;
