with Ada.Text_IO;             use Ada.Text_IO;
with Checks;                  use Checks;
with System.Memory;           use System.Memory;
with System.Storage_Elements; use System.Storage_Elements;

procedure Heap_Light_Test is

   function Malloc (Size : size_t) return System.Address
     with Import, Convention => C, External_Name => "malloc";
   function Calloc (Items, Size : size_t) return System.Address
     with Import, Convention => C, External_Name => "calloc";

   Heap_End : Character
     with Import, Convention => C, External_Name => "__heap_end";

   Last  : constant Integer_Address := To_Integer (Heap_End'Address);
   Half  : size_t with Volatile;
   Block : System.Address;
begin
   Block := Malloc (1);

   --  Memory is not zero after a reset without loss of power

   declare
      Ahead : Storage_Array (1 .. 64)
        with Volatile, Import, Address => Block + 1;
   begin
      Ahead := (others => 16#A5#);
   end;

   Block := Calloc (4, 8);

   declare
      Cleared : Storage_Array (1 .. 32)
        with Volatile, Import, Address => Block;
      Good    : Boolean := True;
   begin
      for Item of Cleared loop
         Good := Good and then Item = 0;
      end loop;
      Check (Good, "calloc clears its memory");
   end;

   --  Each turn takes a quarter of the rest

   declare
      Good : Boolean := True;
      Next : System.Address;
   begin
      while Last - To_Integer (Block) > 256 loop
         Next  := Malloc (size_t ((Last - To_Integer (Block)) / 4));
         Good  := Good and then To_Integer (Next) > To_Integer (Block)
                    and then To_Integer (Next) < Last;
         Block := Next;
         exit when not Good;
      end loop;
      Check (Good, "all of the heap can be used");
   end;

   Finish;
   Put_Line ("before");
   Half  := size_t'Last / 2 + 1;
   Block := Calloc (Half, 2);   --  the product is zero in size_t
   Put_Line ("after" & To_Integer (Block)'Image);
end Heap_Light_Test;
