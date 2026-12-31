--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  A new thread with the call0 ABI: context_switch.S loads a0, a1 and a12 to
--  a15 from the buffer and returns to a0

separate (System.BB.CPU_Primitives)
procedure Initialize_Context
  (Buffer          : not null access Context_Buffer;
   Program_Counter : System.Address;
   Argument        : System.Address;
   Stack_Pointer   : System.Address)
is
   use System.Storage_Elements;

   Thread_Start : constant Word
     with Import, Convention => Asm, External_Name => "__gnat_thread_start";

   Top : constant Integer_Address := To_Integer (Stack_Pointer);
begin
   --  The environment task runs already

   if Program_Counter = Null_Address then
      return;
   end if;

   Buffer.all :=
     (0      => Thread_Start'Address,
      1      => To_Address (Top - Top mod CPU_Specific.Stack_Alignment),
      2      => Program_Counter,
      3      => Argument,
      others => 0);
end Initialize_Context;
