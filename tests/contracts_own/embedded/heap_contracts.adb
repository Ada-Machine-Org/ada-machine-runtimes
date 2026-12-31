with Interfaces;              use Interfaces;
with System.Heap;             use System.Heap;
with System.Storage_Elements; use System.Storage_Elements;
with Checks;                  use Checks;

package body Heap_Contracts is

   use type System.Address;

   Heap_Start : Character
     with Import, Convention => C, External_Name => "__heap_start";
   Heap_End   : Character
     with Import, Convention => C, External_Name => "__heap_end";

   Low  : constant Integer_Address := To_Integer (Heap_Start'Address);
   High : constant Integer_Address := To_Integer (Heap_End'Address);

   type Block is record
      First : Integer_Address := 0;
      Size  : Bytes := 0;
   end record;

   Held : array (1 .. 24) of Block;

   Large : constant array (1 .. 6) of Bytes :=
     (Bytes'Last, Bytes'Last - 1, Bytes'Last - 15, Bytes'Last / 2,
      Bytes'Last / 2 + 1, Bytes'Last - Bytes'Last / 4);

   Seed : Unsigned_32 := 12_345;

   function Random (Below : Unsigned_32) return Unsigned_32;

   function Random (Below : Unsigned_32) return Unsigned_32 is
   begin
      Seed := Seed * 1_103_515_245 + 12_345;
      return Shift_Right (Seed, 8) mod Below;
   end Random;

   procedure Run is
      Where_Good : Boolean := True;   --  aligned, in the heap, apart
      Room_Good  : Boolean := True;
      Free_Good  : Boolean := True;
      Large_Good : Boolean := True;
      Wrong_Good : Boolean := True;
      Got        : Natural := 0;
      Item       : System.Address;
      Room       : Bytes;
      Done       : Boolean;
      N          : Positive;
   begin
      for Turn in 1 .. 4_000 loop
         N := 1 + Integer (Random (Held'Length));

         if Held (N).First /= 0 then
            Item := To_Address (Held (N).First);
            Release (Item, Done);
            Free_Good := Free_Good and then Done;
            Release (Item, Done);
            Free_Good := Free_Good and then not Done;
            Room := Capacity (Item);
            Free_Good := Free_Good and then Room = 0;
            Held (N) := (0, 0);
         else
            Held (N).Size := Bytes
              (Random ((case Random (4) is
                          when 0      => 20,
                          when 1      => 300,
                          when 2      => 5_000,
                          when others => 60_000)));
            Item := Allocate (Held (N).Size);
            Held (N).First := To_Integer (Item);

            if Item /= System.Null_Address then
               Got  := Got + 1;
               Room := Capacity (Item);
               Room_Good := Room_Good
                 and then Room >= Held (N).Size
                 and then Room - Held (N).Size < 16
                 and then Room mod Standard'Maximum_Alignment = 0;
               Where_Good := Where_Good
                 and then Held (N).First mod Standard'Maximum_Alignment = 0
                 and then Held (N).First mod 8 = 0
                 and then Held (N).First > Low
                 and then Held (N).First <= High
                 and then Room <= High - Held (N).First;
               for M in Held'Range loop
                  if M /= N and then Held (M).First /= 0 then
                     Where_Good := Where_Good
                       and then
                         (if Held (M).First < Held (N).First
                          then Held (N).First - Held (M).First
                                 > Held (M).Size
                          else Held (M).First - Held (N).First > Room);
                  end if;
               end loop;
            end if;
         end if;

         --  Any other address is no memory in use

         Item := To_Address
           (case Random (3) is
               when 0      => Integer_Address (Random (2 ** 31)) * 2 + 1,
               when 1      => Low / 16 * 16
                           + Integer_Address (Random (2 ** 16)) * 16 + 4,
               when others => Integer_Address (Random (2 ** 3)));
         Room := Capacity (Item);
         Release (Item, Done);
         Wrong_Good := Wrong_Good and then not Done and then Room = 0;
      end loop;

      for Size of Large loop
         Item := Allocate (Size);
         Large_Good := Large_Good and then Item = System.Null_Address;
      end loop;

      for B of Held loop
         if B.First /= 0 then
            Release (To_Address (B.First), Done);
            Free_Good := Free_Good and then Done;
         end if;
      end loop;

      Check (Where_Good and then Got > 100, "Allocate: where");
      Check (Room_Good,  "Capacity of memory in use");
      Check (Free_Good,  "Release");
      Check (Wrong_Good, "Release and Capacity of a wrong address");
      Check (Large_Good, "Allocate: no block of that size");
   end Run;

end Heap_Contracts;
