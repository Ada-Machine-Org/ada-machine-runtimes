--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with System.Console;
with System.Machine_Reset;

package body System.C_Abort is

   procedure C_Abort is
   begin
      if System.Console.Has_Output then
         for C of String'(ASCII.LF & "abort" & ASCII.LF) loop
            System.Console.Put (C);
         end loop;
      end if;

      System.Machine_Reset.Stop;
   end C_Abort;

end System.C_Abort;
