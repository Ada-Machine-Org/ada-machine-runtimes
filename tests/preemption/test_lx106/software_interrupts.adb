with Interfaces;          use Interfaces;
with System.Machine_Code; use System.Machine_Code;

package body Software_Interrupts is

   procedure Set (Which : Interrupt_ID) is
   begin
      Asm ("wsr %0, intset" & ASCII.LF & ASCII.HT & "rsync",
           Inputs   => Unsigned_32'Asm_Input
             ("r", Shift_Left (1, Natural (Which) - 1)),
           Volatile => True);
   end Set;

end Software_Interrupts;
