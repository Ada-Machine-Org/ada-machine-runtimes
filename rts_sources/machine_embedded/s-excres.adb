--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Ada.Unchecked_Conversion;
with Rts_Config;
with System.Console;
with System.Heap;
with System.Interrupt_Lock;
with System.Machine_Reset;
with System.Storage_Elements;

package body System.Exceptions.Reserve is
   use System.Exceptions.Machine;
   use type System.Storage_Elements.Integer_Address;

   Unit : constant := Standard'Maximum_Alignment;

   Size : constant System.Storage_Elements.Integer_Address :=
     (GNAT_GCC_Exception'Max_Size_In_Storage_Elements + Unit - 1)
        / Unit * Unit;

   type Place is array (1 .. Size) of System.Storage_Elements.Storage_Element
     with Alignment => Unit;
   pragma Suppress_Initialization (Place);

   subtype Place_Number is Natural range 0 .. Rts_Config.Exception_Reserve;
   subtype Place_Index is Place_Number range 1 .. Place_Number'Last;

   Places : array (Place_Index) of aliased Place;
   Used   : array (Place_Index) of Boolean := [others => False]
     with Volatile_Components;

   function To_Access is new Ada.Unchecked_Conversion
     (Address, GNAT_GCC_Exception_Access);

   function New_At (Place : Address) return GNAT_GCC_Exception_Access;
   --  Gives the components their default values

   ------------
   -- New_At --
   ------------

   function New_At (Place : Address) return GNAT_GCC_Exception_Access is
      Item : GNAT_GCC_Exception with Address => Place;
      pragma Unreferenced (Item);
   begin
      return To_Access (Place);
   end New_At;

   --------------
   -- Allocate --
   --------------

   function Allocate return Machine.GNAT_GCC_Exception_Access is
      Before : System.Interrupt_Lock.Previous;
      Result : Address := System.Heap.Allocate (Size);
   begin
      if Result = Null_Address then
         System.Interrupt_Lock.Acquire (Before);
         for I in Places'Range loop
            if not Used (I) then
               Used (I) := True;
               Result   := Places (I)'Address;
               exit;
            end if;
         end loop;
         System.Interrupt_Lock.Release (Before);
      end if;

      if Result = Null_Address then
         if System.Console.Has_Output then
            for C of String'(ASCII.LF & "no memory for an exception"
                             & ASCII.LF)
            loop
               System.Console.Put (C);
            end loop;
         end if;
         System.Machine_Reset.Stop;
      end if;

      return New_At (Result);
   end Allocate;

   ----------
   -- Free --
   ----------

   procedure Free (Item : Machine.GNAT_GCC_Exception_Access) is
      Done : Boolean;
      pragma Unreferenced (Done);
   begin
      for I in Places'Range loop
         if Item.all'Address = Places (I)'Address then
            Used (I) := False;
            return;
         end if;
      end loop;
      System.Heap.Release (Item.all'Address, Done);
   end Free;

end System.Exceptions.Reserve;
