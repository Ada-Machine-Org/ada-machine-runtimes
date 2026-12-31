--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Exceptions.Reserve: memory for exceptions. Each exception that is
--  raised lives outside of the stack until its last handler has ended. The
--  memory comes from the heap, and when that has none left, from a reserve of
--  Exception_Reserve places (a variable of the runtime crate). So
--  Storage_Error can be raised when the heap is empty, and exceptions work in
--  a program without a heap.

with System.Exceptions.Machine;

package System.Exceptions.Reserve is
   pragma Preelaborate;

   package Machine renames System.Exceptions.Machine;

   function Allocate return Machine.GNAT_GCC_Exception_Access;
   --  An occurrence with its default values. Never null: if the reserve is
   --  used up as well, the program stops with a message on the console.

   procedure Free (Item : Machine.GNAT_GCC_Exception_Access);

end System.Exceptions.Reserve;
