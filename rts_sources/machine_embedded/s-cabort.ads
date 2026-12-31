--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.C_Abort: "abort" of the C library, which the unwinder calls when the
--  tables or the stack are damaged

package System.C_Abort is
   pragma Preelaborate;

   procedure C_Abort
     with Export, Convention => C, External_Name => "abort", No_Return;

end System.C_Abort;
