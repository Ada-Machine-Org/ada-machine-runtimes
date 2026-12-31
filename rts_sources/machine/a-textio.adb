--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Ada.Text_IO of the light profiles, on the console of the runtime
--  (Console_FIFO). Output never waits. Get waits until the application or a
--  debug probe has supplied a character.
--
--  No elaboration code: a unit that prints during its own elaboration, or a
--  last chance handler, must not depend on this body.

with System.Text_IO;

package body Ada.Text_IO with
  SPARK_Mode    => Off,
  Refined_State => (File_System => null)
is

   procedure Get (C : out Character) is
   begin
      while not System.Text_IO.Is_Rx_Ready loop
         null;
      end loop;

      C := System.Text_IO.Get;
   end Get;

   procedure New_Line is
   begin
      System.Text_IO.Put (ASCII.LF);
   end New_Line;

   procedure Put (Item : Character) is
   begin
      System.Text_IO.Put (Item);
   end Put;

   procedure Put (Item : String) is
   begin
      for C of Item loop
         System.Text_IO.Put (C);
      end loop;
   end Put;

   procedure Put_Line (Item : String) is
   begin
      Put (Item);
      New_Line;
   end Put_Line;

end Ada.Text_IO;
