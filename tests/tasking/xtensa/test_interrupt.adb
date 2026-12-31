with Interfaces;              use Interfaces;
with System.Machine_Code;     use System.Machine_Code;
with System.Storage_Elements; use System.Storage_Elements;
with Test_Interrupt_Number;   use Test_Interrupt_Number;

package body Test_Interrupt is

   pragma Warnings (Off, "condition is always*");

   Software_Line : constant := 7;

   procedure Request (On : Boolean);

   protected body Handler is

      entry Wait when Seen is
      begin
         Seen := False;
      end Wait;

      function Count return Natural is (N);

      procedure Handle is
      begin
         Request (On => False);
         N    := N + 1;
         Seen := True;
      end Handle;

   end Handler;

   procedure Request (On : Boolean) is
   begin
      if Request_Register /= 0 then
         declare
            Register : Unsigned_32
              with Volatile, Import,
                   Address => To_Address (Request_Register);
         begin
            Register := Boolean'Pos (On);

            --  The request has to be gone when the handler returns

            while not On and then Register /= 0 loop
               null;
            end loop;
         end;

      elsif On then
         Asm ("wsr %0, intset" & ASCII.LF & ASCII.HT & "rsync",
              Inputs   => Unsigned_32'Asm_Input ("r", 2 ** Software_Line),
              Volatile => True);
      end if;
   end Request;

   procedure Trigger is
   begin
      Request (On => True);
   end Trigger;

end Test_Interrupt;
