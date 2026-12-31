with Ada.Exceptions;               use Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Checks;                       use Checks;
with Heap_Users;
with Interfaces;                   use Interfaces;
with System.Memory;
with System.Pool_Global;           pragma Unreferenced (System.Pool_Global);
with System.Storage_Elements;      use System.Storage_Elements;

procedure Heap_Test is

   pragma Default_Storage_Pool (System.Pool_Global.Global_Pool_Object);
   --  The same heap, but by calls that the compiler knows to raise. See
   --  tests/heap_error for "new" without this.

   type Bytes is array (Positive range <>) of Unsigned_8;
   type Bytes_Access is access Bytes;
   procedure Free is new Ada.Unchecked_Deallocation (Bytes, Bytes_Access);

   function Is_Exhausted (E : Exception_Occurrence) return Boolean is
     (Exception_Message (E) = "System.Memory.Alloc: heap exhausted");

   ------------
   -- Random --
   ------------

   Seed : Unsigned_32 := 12_345;

   function Random (Limit : Positive) return Positive;
   function Random (Limit : Positive) return Positive is
   begin
      Seed := Seed * 1_103_515_245 + 12_345;
      return Natural (Shift_Right (Seed, 8) mod Unsigned_32 (Limit)) + 1;
   end Random;

   ------------------
   -- Test_Aligned --
   ------------------

   procedure Test_Aligned;
   --  What the heap gives, and a type that needs more

   procedure Test_Aligned is
      type Line is array (1 .. 32) of Unsigned_8 with Alignment => 32;
      type Line_Access is access Line;
      procedure Free is new Ada.Unchecked_Deallocation (Line, Line_Access);
      Lines : array (1 .. 5) of Line_Access;
      Block : System.Address;
      Good  : Boolean := True;
   begin
      for Size in System.Memory.size_t range 1 .. 40 loop
         Block := System.Memory.Alloc (Size);
         Good := Good
           and then To_Integer (Block) mod Standard'Maximum_Alignment = 0;
         System.Memory.Free (Block);
      end loop;
      Check (Good, "alignment");
      Good := True;
      for L of Lines loop
         L := new Line'(others => 1);
         Good := Good and then To_Integer (L.all'Address) mod 32 = 0;
      end loop;
      for L of Lines loop
         Free (L);
      end loop;
      Check (Good, "alignment of the type");
   end Test_Aligned;

   ---------------
   -- Test_Many --
   ---------------

   procedure Test_Many;
   --  Blocks of random sizes come and go; each keeps what is in it

   procedure Test_Many is
      Items   : array (1 .. 20) of Bytes_Access;
      Intact  : Boolean := True;
      Which   : Positive;
   begin
      for Round in 1 .. 3_000 loop
         Which := Random (Items'Last);
         if Items (Which) /= null then
            for B of Items (Which).all loop
               Intact := Intact and then B = Unsigned_8 (Which);
            end loop;
            Free (Items (Which));
         end if;
         if Random (3) > 1 then
            Items (Which) := new Bytes'(1 .. Random (200) => Unsigned_8 (Which));
         end if;
      end loop;
      for Item of Items loop
         Free (Item);
      end loop;
      Check (Intact, "blocks keep their contents");
      Check (Items (1) = null, "access value after freeing");
   end Test_Many;

   --------------------
   -- Test_Exhausted --
   --------------------

   procedure Test_Exhausted;
   --  Takes everything, raises exceptions while there is nothing, and gives
   --  it back

   procedure Test_Exhausted is

      type Block;
      type Block_Access is access Block;
      type Block (Size : Positive) is record
         Next : Block_Access;
         Data : Bytes (1 .. Size);
      end record;
      procedure Free is new Ada.Unchecked_Deallocation (Block, Block_Access);

      Largest : constant := 2 ** 27;
      First   : Block_Access;
      Total   : Natural := 0;     --  sizes of all blocks
      Count   : Natural := 0;
      Texts   : Natural := 0;
      Next    : Block_Access;

      procedure Take (Size : Positive) with No_Inline;
      procedure Take (Size : Positive) is
      begin
         loop
            Next := new Block (Size);
            Next.Next := First;
            First := Next;
            Count := Count + 1;
            Total := Total + Size;
         end loop;
      exception
         when E : Storage_Error =>
            if Is_Exhausted (E) then
               Texts := Texts + 1;
            end if;
      end Take;

      Size   : Positive := Largest;
      Sizes  : Natural := 0;
      Nested : Boolean := False;
   begin
      while Size >= 8 loop
         Take (Size);
         Size := Size / 2;
         Sizes := Sizes + 1;
      end loop;
      Check (Count > 0 and then Texts = Sizes,
             "Storage_Error when there is no block");

      begin
         raise Program_Error with "one";
      exception
         when E : Program_Error =>
            begin
               First := new Block (100);
            exception
               when F : Storage_Error =>
                  Nested := Exception_Message (E) = "one"
                    and then Is_Exhausted (F);
            end;
      end;
      Check (Nested, "exceptions without a heap");

      while First /= null loop
         Next := First.Next;
         Free (First);
         First := Next;
      end loop;

      Next := new Block (Total);
      Check (True, "freed blocks become one again");
      Free (Next);
   end Test_Exhausted;

   ----------------
   -- Test_Twice --
   ----------------

   procedure Test_Twice;
   procedure Test_Twice is
      One : Bytes_Access := new Bytes (1 .. 10);
      Two : Bytes_Access := One;
   begin
      Free (One);
      Free (Two);
      Check (False, "freeing twice");
   exception
      when Program_Error =>
         Check (True, "freeing twice");
   end Test_Twice;

   ---------------
   -- Test_Pool --
   ---------------

   procedure Test_Pool;
   procedure Test_Pool is
      type Small_Access is access Integer with Storage_Size => 64;
      Item  : Small_Access;
      Count : Natural := 0;
   begin
      loop
         Item := new Integer'(Count);
         Count := Count + 1;
         if Item.all < 0 or else Count > 100 then
            exit;
         end if;
      end loop;
      Check (False, "Storage_Size of an access type");
   exception
      when Storage_Error =>
         Check (Count in 1 .. 16, "Storage_Size of an access type");
   end Test_Pool;

begin
   Test_Aligned;
   Test_Many;
   Test_Exhausted;
   Test_Twice;
   Test_Pool;

   Heap_Users.Start;
   Check (Heap_Users.Tasks_Are_Right, "several tasks");
   Finish;
end Heap_Test;
