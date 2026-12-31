--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Own_Console: forwards the text of the console, as an application with a
--  UART does it. The assertions are what it may rely on.
--  Runtime: any, for example light_stm32f4.

with Console_FIFO;
with Interfaces;

package Own_Console
  with SPARK_Mode
is
   subtype Packet is Console_FIFO.Byte_Array (1 .. 16);

   type Counter is new Interfaces.Unsigned_32;

   procedure Forward (Sum : out Counter)
     with Always_Terminates;
   --  Takes what waits and adds the bytes up

   procedure Feed_Line (Text : Console_FIFO.Byte_Array; Fed : out Natural)
     with Always_Terminates,
          Pre  => Text'Last < Natural'Last,
          Post => Fed <= Text'Length;
   --  Gives Text to the input until it is full

   procedure Read_Input (Item : out Character; Found : out Boolean)
     with Always_Terminates,
          Post => (if not Found then Item = ASCII.NUL);

   procedure Read_Service (Item : out Character)
     with Always_Terminates;
   --  The same through System.Text_IO

   procedure Report (Value : Integer; Text : String)
     with Always_Terminates;
   --  Through GNAT.IO, which never waits

end Own_Console;
