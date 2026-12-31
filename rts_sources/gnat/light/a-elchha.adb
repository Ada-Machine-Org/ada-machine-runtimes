------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--    A D A . E X C E P T I O N S . L A S T _ C H A N C E _ H A N D L E R   --
--                                                                          --
--                                 B o d y                                  --
--                                                                          --
--          Copyright (C) 2012-2025, Free Software Foundation, Inc.         --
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

--  Default last chance handler for no propagation runtimes

with System.Console;
with System.Machine_Reset;
with System.Storage_Elements;

procedure Ada.Exceptions.Last_Chance_Handler
  (Msg : System.Address; Line : Integer)
is
   use System.Storage_Elements;

   procedure Put (Text : String);
   procedure Put (Text : System.Address);
   --  Put for a nul-terminated string (a C string)

   procedure Put (Value : Natural);

   ---------
   -- Put --
   ---------

   procedure Put (Text : String) is
   begin
      for C of Text loop
         System.Console.Put (C);
      end loop;
   end Put;

   procedure Put (Text : System.Address) is
      Next : System.Address := Text;
   begin
      loop
         declare
            C : Character with Import, Address => Next;
         begin
            exit when C = ASCII.NUL;
            System.Console.Put (C);
         end;

         Next := Next + 1;
      end loop;
   end Put;

   procedure Put (Value : Natural) is
      Unit : Positive := 1;
      Rest : Natural := Value;
   begin
      while Value / Unit >= 10 loop
         Unit := Unit * 10;
      end loop;

      loop
         System.Console.Put
           (Character'Val (Character'Pos ('0') + Rest / Unit));
         Rest := Rest mod Unit;
         exit when Unit = 1;
         Unit := Unit / 10;
      end loop;
   end Put;

begin
   --  Without a console nothing of the text gets into the program

   if System.Console.Has_Output then
      Put (ASCII.LF & "unhandled exception");

      if Line /= 0 then
         Put (" at ");
         Put (Msg);
         Put (":");
         Put (Natural (Line));
      else
         Put (": ");
         Put (Msg);
      end if;

      Put ((1 => ASCII.LF));
   end if;

   System.Machine_Reset.Stop;
end Ada.Exceptions.Last_Chance_Handler;
