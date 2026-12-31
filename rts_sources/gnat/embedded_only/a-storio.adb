------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--                       A D A . S T O R A G E _ I O                        --
--                                                                          --
--                                 B o d y                                  --
--                                                                          --
--          Copyright (C) 1992-2026, Free Software Foundation, Inc.         --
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

with Ada.Unchecked_Conversion;

package body Ada.Storage_IO is

   use System.Storage_Elements;

   type Buffer_Ptr is access all Buffer_Type;
   type Elmt_Ptr   is access all Element_Type;

   function To_Buffer_Ptr is
     new Ada.Unchecked_Conversion (Elmt_Ptr, Buffer_Ptr);

   function To_Elmt_Ptr is
     new Ada.Unchecked_Conversion (System.Address, Elmt_Ptr);

   pragma No_Strict_Aliasing (Buffer_Ptr);
   pragma No_Strict_Aliasing (Elmt_Ptr);

   function Is_Smaller (Constrained_Item : Boolean) return Boolean is
     (Constrained_Item and then not Element_Type'Constrained)
     with Inline;
   --  True for a constrained object of a type with default discriminants. It
   --  can be smaller than the buffer, which has room for every value of the
   --  type. An object that an access value designates counts as constrained,
   --  also if it's a variable that isn't.

   function Length (Item_Size : Long_Long_Integer) return Storage_Count is
     (Storage_Count
        (Long_Long_Integer'Min
           (Long_Long_Integer (Buffer_Size),
            (Item_Size + System.Storage_Unit - 1) / System.Storage_Unit)));
   --  Storage elements of the buffer that belong to an object of this size

   procedure Read_Smaller (Buffer : Buffer_Type; Item : in out Element_Type)
     with No_Inline;
   --  Read for an object that can be smaller than the buffer. This is apart
   --  from Read, as only this needs memory for a copy.

   ----------
   -- Read --
   ----------

   procedure Read (Buffer : Buffer_Type; Item : out Element_Type) is
   begin
      if Is_Smaller (Item'Constrained) then
         Read_Smaller (Buffer, Item);
      else
         To_Buffer_Ptr (Item'Unrestricted_Access).all := Buffer;
      end if;
   end Read;

   ------------------
   -- Read_Smaller --
   ------------------

   procedure Read_Smaller (Buffer : Buffer_Type; Item : in out Element_Type) is
      Copy : aliased Buffer_Type := Buffer
        with Alignment => Standard'Maximum_Alignment;
      View : constant Elmt_Ptr := To_Elmt_Ptr (Copy'Address);
      --  The value in the buffer. An object of the type itself would be
      --  initialized, which can raise an exception, and finalized, which
      --  would free what belongs to Item.

   begin
      --  An assignment of controlled parts would count references that Write
      --  has not counted. So this copies the bytes. It can see that the value
      --  has another size, but not other discriminants with the same size:
      --  reading such a value into a constrained object is erroneous.

      if Element_Type'Has_Tagged_Values then
         if Long_Long_Integer'(View.all'Size) /= Item'Size then
            raise Constraint_Error;
         end if;

         declare
            Last : constant Storage_Count := Length (Item'Size);
         begin
            To_Buffer_Ptr (Item'Unrestricted_Access) (1 .. Last) :=
              Copy (1 .. Last);
         end;

      --  The assignment checks that the discriminants are the same

      else
         Item := View.all;
      end if;
   end Read_Smaller;

   -----------
   -- Write --
   -----------

   procedure Write (Buffer : out Buffer_Type; Item : Element_Type) is
   begin
      if not Is_Smaller (Item'Constrained) then
         Buffer := To_Buffer_Ptr (Item'Unrestricted_Access).all;
      else
         declare
            Last : constant Storage_Count := Length (Item'Size);
         begin
            Buffer (1 .. Last) :=
              To_Buffer_Ptr (Item'Unrestricted_Access) (1 .. Last);
            Buffer (Last + 1 .. Buffer_Size) := [others => 0];
         end;
      end if;
   end Write;

end Ada.Storage_IO;
