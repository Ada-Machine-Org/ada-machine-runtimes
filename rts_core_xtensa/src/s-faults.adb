--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with System.Console;
with System.Fault_Handling;
with System.Storage_Elements; use System.Storage_Elements;

package body System.Faults is

   use type System.Fault_Reports.Word;

   procedure Put (Text : String; Value : Word);
   --  Writes Text and Value in hexadecimal

   ---------
   -- Put --
   ---------

   procedure Put (Text : String; Value : Word) is
      Digit : constant String := "0123456789abcdef";
      Rest  : Word := Value;
   begin
      for C of Text loop
         System.Console.Put (C);
      end loop;

      for I in 1 .. 8 loop
         System.Console.Put (Digit (Digit'First + Natural (Rest / 2 ** 28)));
         Rest := Rest * 16;
      end loop;
   end Put;

   ------------
   -- Handle --
   ------------

   procedure Handle (Vector, Cause, PC, Address, PS, LR : Word) is
      Is_Access : constant Boolean := Cause in 3 | 9 | 13 | 15 | 24 .. 29;
      --  Of data: not there, not allowed, or not aligned

      Is_Interrupt : constant Boolean := Cause = 4;
      --  Without a handler; Address has the lines then

      Caller : constant Word :=
        (if LR = 0 then 0 else (LR and 16#3FFF_FFFF#) or 16#4000_0000#);
      --  With the windowed ABI, the upper two bits of a return address are the
      --  size of the call. All code is at 16#4...#.
   begin
      System.Fault_Handling.Start;

      if System.Console.Has_Output then
         Put (ASCII.LF & "fault ", Vector);
         Put (" cause ", Cause);
         Put (" pc ", PC);
         Put (" address ", Address);
         Put (" ps ", PS);
         Put (" lr ", Caller);
         System.Console.Put (ASCII.LF);
      end if;

      System.Fault_Handling.Finish
        ((Number       => Vector,
          Status       => (if Is_Interrupt then Address else Cause),
          PC           => To_Address (Integer_Address (PC)),
          Caller       => To_Address (Integer_Address (Caller)),
          Data_Address =>
            (if Is_Access then To_Address (Integer_Address (Address))
             else Null_Address)));
   end Handle;

end System.Faults;
