--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with System.Console;
with System.Fault_Handling;
with System.Machine_Reset;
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

      for I in 1 .. Word'Size / 4 loop
         System.Console.Put
           (Digit (Digit'First + Natural (Rest / 2 ** (Word'Size - 4))));
         Rest := Rest * 16;
      end loop;
   end Put;

   ------------
   -- Handle --
   ------------

   procedure Handle (Cause, PC, Value, RA : Word) is
      Is_Access : constant Boolean :=
        Cause in 4 .. 7 | 13 | 15;
      --  Of data: misaligned, not allowed, or not in the page table. For the
      --  fetch of an instruction, PC says it.
   begin
      System.Fault_Handling.Start;

      if System.Console.Has_Output then
         Put (ASCII.LF & "fault ", Cause);
         Put (" pc ", PC);
         Put (" value ", Value);
         Put (" ra ", RA);
         System.Console.Put (ASCII.LF);
      end if;

      System.Fault_Handling.Finish
        ((Number       => Cause,
          Status       => Value,
          PC           => To_Address (Integer_Address (PC)),
          Caller       => To_Address (Integer_Address (RA)),
          Data_Address =>
            (if Is_Access then To_Address (Integer_Address (Value))
             else Null_Address)));
   end Handle;

   ---------------
   -- Stop_With --
   ---------------

   procedure Stop_With (Message : String) is
   begin
      if System.Console.Has_Output then
         for C of Message loop
            System.Console.Put (C);
         end loop;

         System.Console.Put (ASCII.LF);
      end if;

      System.Machine_Reset.Stop;
   end Stop_With;

end System.Faults;
