--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Memory_Length: strlen. The compiler replaces a loop that looks for
--  the end of a C string by a call of it.

with System.Memory_Types;

package System.Memory_Length is
   pragma Preelaborate;

   function strlen (Str : Address) return Memory_Types.size_t
     with Export, Convention => C, External_Name => "strlen";

end System.Memory_Length;
