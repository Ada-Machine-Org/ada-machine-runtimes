--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Console_FIFO: where the output of Ada.Text_IO goes, and the only console
--  this runtime has (README section 10.3, decision D15). The runtime writes
--  characters into a buffer in RAM. A debug probe reads them there (the layout
--  is that of SEGGER RTT), or the application forwards them to a UART, to USB
--  or to whatever the product has. The runtime itself never touches a
--  peripheral and never waits for a reader.
--
--  The size is the configuration variable Console_Size of the runtime crate.
--  With 0 there is no buffer: output is dropped and costs no RAM.
--
--  One consumer at a time: a probe or the application, not both.

with Interfaces;
with System.Console;

package Console_FIFO
  with SPARK_Mode, Preelaborate
is
   subtype Byte is System.Console.Byte;
   subtype Byte_Array is System.Console.Byte_Array;

   function Capacity return Natural renames System.Console.Capacity;
   --  Bytes the FIFO can hold; 0 if it is compiled out.

   function Available return Natural renames System.Console.Available;
   --  Bytes that wait to be read.

   procedure Read (Into : out Byte_Array; Last : out Integer)
     renames System.Console.Read;
   --  Takes the oldest bytes, as many as there are and as fit, into
   --  Into (Into'First .. Last). Never waits.

   function Dropped return Interfaces.Unsigned_32
     renames System.Console.Dropped;
   --  Bytes lost because nobody read them in time. Stays at the largest value
   --  of a machine integer instead of wrapping around.

   procedure Feed (Data : Byte; Accepted : out Boolean)
     renames System.Console.Feed;
   --  Gives one byte to Ada.Text_IO.Get. Not accepted when the input buffer is
   --  full or compiled out.

end Console_FIFO;
