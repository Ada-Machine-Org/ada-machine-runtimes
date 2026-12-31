--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Console_Ring: the arithmetic of a ring buffer with one producer and
--  one consumer, apart from the memory it describes, so that it can be proved.
--
--  A ring of Size bytes holds at most Size - 1, so that Read = Write always
--  means "empty". This is also the convention of SEGGER RTT.

package System.Console_Ring
  with SPARK_Mode, Pure
is
   Max_Size : constant := 2 ** 14;
   --  Fits the 16-bit Integer of AVR.

   subtype Ring_Size is Integer range 2 .. Max_Size;
   subtype Offset is Integer range 0 .. Max_Size - 1;

   function Used (Write, Read : Offset; Size : Ring_Size) return Offset is
     (if Write >= Read then Write - Read else Size - Read + Write)
     with Pre  => Write < Size and then Read < Size,
          Post => Used'Result < Size;

   function Next (Position : Offset; Size : Ring_Size) return Offset is
     (if Position = Size - 1 then 0 else Position + 1)
     with Pre  => Position < Size,
          Post => Next'Result < Size;

   function Is_Full (Write, Read : Offset; Size : Ring_Size) return Boolean is
     (Next (Write, Size) = Read)
     with Pre  => Write < Size and then Read < Size,
          Post => Is_Full'Result = (Used (Write, Read, Size) = Size - 1);

   procedure Lemma_Push (Write, Read : Offset; Size : Ring_Size)
     with Ghost, Global => null, Always_Terminates,
          Pre  => Write < Size and then Read < Size
                    and then not Is_Full (Write, Read, Size),
          Post => Used (Next (Write, Size), Read, Size)
                    = Used (Write, Read, Size) + 1;
   --  Writing one byte makes the ring longer by one, and never empty.

   procedure Lemma_Pop (Write, Read : Offset; Size : Ring_Size)
     with Ghost, Global => null, Always_Terminates,
          Pre  => Write < Size and then Read < Size and then Write /= Read,
          Post => Used (Write, Next (Read, Size), Size)
                    = Used (Write, Read, Size) - 1;
   --  Reading one byte makes it shorter by one, and never full.

end System.Console_Ring;
