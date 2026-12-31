--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Text_IO on the console of the runtime. The spec is that of FSF GNAT;
--  nothing here waits: what does not fit into the buffer is counted as
--  dropped (System.Console).

with System.Console;

package body System.Text_IO
  with SPARK_Mode
is

   procedure Initialize is null;

   function Is_Tx_Ready return Boolean is (True);

   procedure Put (C : Character) is
   begin
      System.Console.Put (C);
   end Put;

   function Use_Cr_Lf_For_New_Line return Boolean is (False);

   function Is_Rx_Ready return Boolean is
   begin
      return System.Console.Input_Ready;
   end Is_Rx_Ready;

   function Get return Character is
      Item  : Character;
      Found : Boolean;
      pragma Unreferenced (Found);
   begin
      System.Console.Try_Get (Item, Found);
      return Item;
   end Get;

end System.Text_IO;
