------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--    A D A . E X C E P T I O N S . L A S T _ C H A N C E _ H A N D L E R   --
--                                                                          --
--                                 B o d y                                  --
--                                                                          --
--          Copyright (C) 2003-2025, Free Software Foundation, Inc.         --
--                                                                          --
-- GNAT is free software;  you can  redistribute it  and/or modify it under --
-- terms of the  GNU General Public License as published  by the Free Soft- --
-- ware  Foundation;  either version 3,  or (at your option) any later ver- --
-- sion.  GNAT is distributed in the hope that it will be useful, but WITH- --
-- OUT ANY WARRANTY;  without even the  implied warranty of MERCHANTABILITY --
-- or FITNESS FOR A PARTICULAR PURPOSE.                                     --
--                                                                          --
-- As a special exception under Section 7 of GPL version 3, you are granted --
-- additional permissions described in the GCC Runtime Library Exception,   --
-- version 3.1, as published by the Free Software Foundation.               --
--                                                                          --
-- You should have received a copy of the GNU General Public License and    --
-- a copy of the GCC Runtime Library Exception along with this program;     --
-- see the files COPYING3 and COPYING.RUNTIME respectively.  If not, see    --
-- <http://www.gnu.org/licenses/>.                                          --
--                                                                          --
-- GNAT was originally developed  by the GNAT team at  New York University. --
-- Extensive contributions were provided by Ada Core Technologies Inc.      --
--                                                                          --
------------------------------------------------------------------------------

with System.Console;
with System.Machine_Reset;
with System.Storage_Elements;

--  Default last chance handler of the runtimes with exception propagation

--  It writes the name of the exception, its message and the traceback to the
--  console. The handler may run because a stack or the heap is used up, so it
--  uses only the primary stack and little of that.

procedure Ada.Exceptions.Last_Chance_Handler (Except : Exception_Occurrence) is
   use System.Storage_Elements;

   procedure Put (Text : String);
   procedure Put_Name (Id : not null Exception_Id);
   procedure Put (Value : Integer_Address);
   --  In hexadecimal

   ---------
   -- Put --
   ---------

   procedure Put (Text : String) is
   begin
      for C of Text loop
         System.Console.Put (C);
      end loop;
   end Put;

   procedure Put (Value : Integer_Address) is
      Digit : constant String := "0123456789abcdef";
      Unit  : Integer_Address := 1;
      Rest  : Integer_Address := Value;
   begin
      while Value / Unit >= 16 loop
         Unit := Unit * 16;
      end loop;

      Put ("0x");

      loop
         System.Console.Put (Digit (Digit'First + Natural (Rest / Unit)));
         Rest := Rest mod Unit;
         exit when Unit = 1;
         Unit := Unit / 16;
      end loop;
   end Put;

   --------------
   -- Put_Name --
   --------------

   procedure Put_Name (Id : not null Exception_Id) is
      Name : String (1 .. Id.Name_Length - 1)
        with Import, Address => Id.Full_Name;
   begin
      Put (Name);
   end Put_Name;

begin
   --  Without a console nothing of the text gets into the program

   if System.Console.Has_Output then
      Put (ASCII.LF & "unhandled exception: ");

      if Except.Id /= null then
         Put_Name (Except.Id);
      end if;

      Put (ASCII.LF & "message: ");
      Put (Except.Msg (1 .. Except.Msg_Length));

      --  The addresses are there if the program was bound with -E

      if Except.Num_Tracebacks > 0 then
         Put (ASCII.LF & "traceback:");

         for J in 1 .. Except.Num_Tracebacks loop
            Put (" ");
            Put (To_Integer (Except.Tracebacks (J)));
         end loop;
      end if;

      Put ((1 => ASCII.LF));
   end if;

   --  Stop the machine

   System.Machine_Reset.Stop;
end Ada.Exceptions.Last_Chance_Handler;
