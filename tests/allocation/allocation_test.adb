with Ada.Unchecked_Deallocation;
with Checks;                  use Checks;
with System.Storage_Elements; use System.Storage_Elements;

procedure Allocation_Test is

   -----------
   -- Pools --
   -----------

   type Line is array (1 .. 8) of Integer with Alignment => 32;
   type Line_Access is access Line;
   for Line_Access'Storage_Size use 10 * (Line'Size / System.Storage_Unit);
   procedure Free is new Ada.Unchecked_Deallocation (Line, Line_Access);

   function Aligned (Item : Line_Access; To : Integer_Address) return Boolean;
   function Aligned (Item : Line_Access; To : Integer_Address) return Boolean
   is (To_Integer (Item.all'Address) mod To = 0);

   function Is_Null (Item : Line_Access) return Boolean;
   function Is_Null (Item : Line_Access) return Boolean is (Item = null);
   pragma No_Inline (Is_Null);

   procedure Fixed_Size;
   procedure Fixed_Size is
      Items : array (1 .. 10) of Line_Access;
      One   : Line_Access;
      Good  : Boolean := True;
   begin
      for I in Items'Range loop
         Items (I) := new Line'(others => I);
         Good := Good and then Aligned (Items (I), 32);
      end loop;
      Check (Good, "pool: alignment");
      Check ((for all I in Items'Range =>
                (for all X of Items (I).all => X = I)), "pool: contents");
      begin
         One := new Line;
         Check (Is_Null (One), "pool: full");
      exception
         when Storage_Error => Check (True, "pool: full");
      end;
      Free (Items (3));
      Free (Items (7));
      Items (3) := new Line'(others => 33);
      Items (7) := new Line'(others => 77);
      Check (Aligned (Items (3), 32) and then Aligned (Items (7), 32),
             "pool: alignment after deallocation");
      Check ((for all I in Items'Range =>
                (for all X of Items (I).all =>
                   X = (if I in 3 | 7 then I * 11 else I))),
             "pool: contents after deallocation");
   end Fixed_Size;

   --  Objects of different sizes in one pool

   type Lines is array (Positive range <>) of Line;
   type Block (Length : Positive) is record
      Item : Lines (1 .. Length);
   end record;
   type Block_Access is access Block;
   for Block_Access'Storage_Size use 640;
   procedure Free is new Ada.Unchecked_Deallocation (Block, Block_Access);

   procedure Variable_Size;
   procedure Variable_Size is
      function Good (Item : Block_Access) return Boolean is
        (To_Integer (Item.all'Address) mod 32 = 0
           and then To_Integer (Item.Item'Address) mod 32 = 0);

      A, B, C : Block_Access;
   begin
      A := new Block (1);
      B := new Block (3);
      C := new Block (2);
      Check (Good (A) and then Good (B) and then Good (C),
             "pool with sizes: alignment");
      A.Item := (others => (others => 1));
      B.Item := (others => (others => 2));
      C.Item := (others => (others => 3));
      Free (B);
      B := new Block (2);
      B.Item := (others => (others => 4));
      Check (Good (B)
               and then A.Item = (1 .. 1 => (1 .. 8 => 1))
               and then B.Item = (1 .. 2 => (1 .. 8 => 4))
               and then C.Item = (1 .. 2 => (1 .. 8 => 3)),
             "pool with sizes: contents");
   end Variable_Size;

   --  The memory of a freed object is enough for another of the same size, and
   --  a pool that is too small for any object has none.

   type Integer_Array is array (Positive range <>) of Integer;

   procedure Dirty_Stack;
   procedure Dirty_Stack is
      Values : Integer_Array (1 .. 200) := (others => 16#0FFF_FFF1#)
        with Volatile;
   begin
      Values (1) := 0;
   end Dirty_Stack;
   pragma No_Inline (Dirty_Stack);

   procedure Small_Pools (Size : Integer);
   procedure Small_Pools (Size : Integer) is
      type Text_Access is access String;
      for Text_Access'Storage_Size use Size;
      procedure Free is new Ada.Unchecked_Deallocation (String, Text_Access);
      A : Text_Access;
   begin
      for Round in 1 .. 5 loop
         A := new String'(1 .. 20 => 'x');
         Free (A);
      end loop;
      Check (Size > 40, "pool of" & Size'Image);
   exception
      when Storage_Error => Check (Size < 40, "pool of" & Size'Image);
   end Small_Pools;

begin
   Fixed_Size;
   Variable_Size;
   for Size of Integer_Array'(48, 0, 4, 8, 12, 16, 24, 31) loop
      Dirty_Stack;
      Small_Pools (Size);
   end loop;
   Finish;
end Allocation_Test;
