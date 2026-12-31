--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with GNAT.IO;
with System.Console;
with System.Text_IO;

package body Own_Console
  with SPARK_Mode
is
   use Interfaces;

   -------------
   -- Forward --
   -------------

   procedure Forward (Sum : out Counter) is
      Data    : Packet with Relaxed_Initialization;
      Last    : Integer;
      Waiting : Natural;
      Lost    : Unsigned_32;
   begin
      Sum := 0;

      Waiting := Console_FIFO.Available;
      pragma Assert (Waiting <= Console_FIFO.Capacity);
      pragma Assert (if not System.Console.Has_Output then Waiting = 0);

      Console_FIFO.Read (Data, Last);
      pragma Assert (Last in 0 .. 16);
      pragma Assert (Last <= Console_FIFO.Capacity);
      pragma Assert (if Console_FIFO.Capacity = 0 then Last = 0);

      for I in 1 .. Last loop
         Sum := Sum + Counter (Data (I));
      end loop;

      Lost := Console_FIFO.Dropped;
      pragma Assert (if Console_FIFO.Capacity = 0 then Lost = 0);
      pragma Assert (Lost <= 2 ** Integer'Size - 1);
   end Forward;

   ---------------
   -- Feed_Line --
   ---------------

   procedure Feed_Line (Text : Console_FIFO.Byte_Array; Fed : out Natural) is
      Accepted : Boolean;
   begin
      Fed := 0;
      for I in Text'Range loop
         pragma Loop_Invariant (Fed <= I - Text'First);
         Console_FIFO.Feed (Text (I), Accepted);
         pragma Assert (if not System.Console.Has_Input then not Accepted);
         exit when not Accepted;
         Fed := Fed + 1;
      end loop;
   end Feed_Line;

   ----------------
   -- Read_Input --
   ----------------

   procedure Read_Input (Item : out Character; Found : out Boolean) is
      Ready : Boolean;
   begin
      Ready := System.Console.Input_Ready;
      pragma Assert (if Ready then System.Console.Has_Input);
      System.Console.Try_Get (Item, Found);
      pragma Assert (if not System.Console.Has_Input then not Found);
   end Read_Input;

   ------------------
   -- Read_Service --
   ------------------

   procedure Read_Service (Item : out Character) is
   begin
      pragma Assert (System.Text_IO.Is_Tx_Ready);
      pragma Assert (not System.Text_IO.Use_Cr_Lf_For_New_Line);
      Item := System.Text_IO.Get;
      pragma Assert
        (if not System.Console.Has_Input then Item = ASCII.NUL);
      System.Text_IO.Put (Item);
   end Read_Service;

   ------------
   -- Report --
   ------------

   procedure Report (Value : Integer; Text : String) is
   begin
      GNAT.IO.Put (Text);
      GNAT.IO.Put (Value);
      GNAT.IO.New_Line;
   end Report;

end Own_Console;
