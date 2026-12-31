--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with System.Console;
with System.Fault_Handling;
with System.Storage_Elements; use System.Storage_Elements;

package body System.Faults is

   use type System.Fault_Reports.Word;

   CFSR : Word
     with Volatile, Import, Address => To_Address (16#E000_ED28#);
   --  Configurable Fault Status Register; reads as zero on Armv6-M

   MMFAR : Address
     with Volatile, Import, Address => To_Address (16#E000_ED34#);
   BFAR  : Address
     with Volatile, Import, Address => To_Address (16#E000_ED38#);
   --  The data address of a memory management fault and of a bus fault

   MMFAR_Valid : constant := 2 ** 7;
   BFAR_Valid  : constant := 2 ** 15;

   Stack_Overflow : constant := 2 ** 20;
   --  A stack limit register was hit; Armv8-M only, reserved before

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
      Status : Word;
      Data   : Address := Null_Address;
   begin
      System.Fault_Handling.Start;
      Status := CFSR;

      if (Status / BFAR_Valid) mod 2 = 1 then
         Data := BFAR;
      elsif (Status / MMFAR_Valid) mod 2 = 1 then
         Data := MMFAR;
      end if;

      if System.Console.Has_Output then
         Put (ASCII.LF & "fault ", Exception_Number);
         Put (" pc ", PC);
         Put (" lr ", LR);
         Put (" status ", Status);

         if (Status / Stack_Overflow) mod 2 = 1 then
            for C of String'(" stack overflow") loop
               System.Console.Put (C);
            end loop;
         end if;

         System.Console.Put (ASCII.LF);
      end if;

      System.Fault_Handling.Finish
        ((Number       => Exception_Number,
          Status       => Status,
          PC           => To_Address (Integer_Address (PC)),
          Caller       => To_Address (Integer_Address (LR)),
          Data_Address => Data));
   end Handle;

end System.Faults;
