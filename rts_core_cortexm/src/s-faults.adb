--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with Interfaces;
with System.Console;
with System.Fault_Handling;
with System.Faults.Registers;
with System.Storage_Elements; use System.Storage_Elements;

package body System.Faults is

   use type Interfaces.Unsigned_32;
   use type System.Fault_Reports.Word;

   use Registers;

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

   procedure Handle (Exception_Number, PC, LR : Word) is
      Status : Interfaces.Unsigned_32;
      Data   : Address := Null_Address;
   begin
      System.Fault_Handling.Start;
      Status := SCB_CFSR;

      if (Status and SCB_CFSR_BFARVALID) /= 0 then
         Data := To_Address (Integer_Address (SCB_BFAR));
      elsif (Status and SCB_CFSR_MMARVALID) /= 0 then
         Data := To_Address (Integer_Address (SCB_MMFAR));
      end if;

      if System.Console.Has_Output then
         Put (ASCII.LF & "fault ", Exception_Number);
         Put (" pc ", PC);
         Put (" lr ", LR);
         Put (" status ", Word (Status));

         if (Status and SCB_CFSR_STKOF) /= 0 then
            for C of String'(" stack overflow") loop
               System.Console.Put (C);
            end loop;
         end if;

         System.Console.Put (ASCII.LF);
      end if;

      System.Fault_Handling.Finish
        ((Number       => Exception_Number,
          Status       => Word (Status),
          PC           => To_Address (Integer_Address (PC)),
          Caller       => To_Address (Integer_Address (LR)),
          Data_Address => Data));
   end Handle;

end System.Faults;
