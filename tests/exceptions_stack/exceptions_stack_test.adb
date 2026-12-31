--  Exceptions handled in a loop, next to an object of dynamic size. The call
--  that raises has arguments on the stack. The compiler makes room for them
--  before the call, and the handler has to give it back, also that of objects
--  in the block that the exception leaves.

with Checks;  use Checks;
with Raising; use Raising;
with System.Storage_Elements;

procedure Exceptions_Stack_Test is

   use type System.Storage_Elements.Integer_Address;

   Size  : Natural := 20 with Volatile;
   Count : Natural := 0;

   procedure Loops (N : Natural) with No_Inline;

   procedure Loops (N : Natural) is
      Text : String (1 .. N) := (others => 'x');
      pragma Volatile (Text);
   begin
      for Round in 1 .. 50 loop
         begin
            Raises (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, Round);
         exception
            when Lost =>
               Count := Count + 1;
         end;
      end loop;
      Check ((for all C of Text => C = 'x'), "the object keeps its value");
   end Loops;

   --  With an object of dynamic size in the block that the exception leaves

   procedure Inner (N : Natural) with No_Inline;

   procedure Inner (N : Natural) is
   begin
      for Round in 1 .. 50 loop
         begin
            declare
               Text : String (1 .. N) := (others => 'x');
               pragma Volatile (Text);
            begin
               Raises (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, Text'Length);
            end;
         exception
            when Lost =>
               Count := Count + 1;
         end;
      end loop;
   end Inner;

   --  With so many arguments that ARM moves the stack pointer for them,
   --  without any object of dynamic size

   procedure Large with No_Inline;

   procedure Large is
      Text : String (1 .. 20) := (others => 'x');
      pragma Volatile (Text);
      Item : constant Block := (Values => (others => 7));
   begin
      for Round in 1 .. 5 loop
         begin
            Raises_Large (Item, Round);
         exception
            when Lost =>
               Count := Count + 1;
         end;
      end loop;
      Check ((for all C of Text => C = 'x'), "many arguments: the object");
   end Large;

begin
   Loops (Size);
   Check (Count = 50, "every exception is handled");
   Check (Sum = 50 * 66 + 1275, "the arguments");
   Check (First = Last, "the stack is as large as before");

   First := 0;
   Count := 0;
   Inner (Size);
   Check (Count = 50, "object in the block: every exception is handled");
   Check (First = Last, "object in the block: the stack");

   First := 0;
   Count := 0;
   Large;
   Check (Count = 5, "many arguments: every exception is handled");
   Check (First = Last, "many arguments: the stack");
   Finish;
end Exceptions_Stack_Test;
