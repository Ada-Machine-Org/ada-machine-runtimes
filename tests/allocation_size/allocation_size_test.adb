with Ada.Containers; use Ada.Containers;
with Checks;         use Checks;
with Instances;      use Instances;

procedure Allocation_Size_Test is

   -----------
   -- Sizes --
   -----------

   Large : Count_Type := 2 ** 30 with Volatile, Export;
   --  Elements of four bytes. The size of so many is 0 modulo 2 ** 32.

   procedure Containers;
   procedure Containers is
      Name : constant String := "To_Vector, Reserve_Capacity";
   begin
      declare
         V : Numbers.Vector;
      begin
         V.Reserve_Capacity (Large + 1);
         Check (False, Name & ": vector");
      exception
         when Storage_Error => Check (V.Is_Empty, Name & ": vector");
      end;
      begin
         Check (Texts.To_Vector (Large).Is_Empty,
                Name & ": indefinite vector");
      exception
         when Storage_Error => Check (True, Name & ": indefinite vector");
      end;
      begin
         Check (Bounded.To_Vector (Large).Is_Empty,
                Name & ": bounded vector");
      exception
         when Storage_Error => Check (True, Name & ": bounded vector");
      end;
      declare
         M : Maps.Map;
      begin
         M.Include ("one", 1);
         begin
            M.Reserve_Capacity (Count_Type'Last);
            Check (False, Name & ": map");
         exception
            when Storage_Error => Check (True, Name & ": map");
         end;
         M.Include ("two", 2);
         Check (M ("one") = 1 and then M ("two") = 2, "map after that");
      end;
   end Containers;

   type Matrix is array (Integer range <>, Integer range <>) of Integer;
   type Table (Rows, Columns : Integer) is record
      Data : Matrix (1 .. Rows, 1 .. Columns);
   end record;
   type Table_Access is access Table;

   --  No product of these fits, but the last one is of no length

   function Is_Null (Item : Table_Access) return Boolean;
   function Is_Null (Item : Table_Access) return Boolean is (Item = null);
   pragma No_Inline (Is_Null);

   procedure Tables;
   procedure Tables is
      T : Table_Access;
   begin
      begin
         T := new Table (Integer (Large), Integer (Large));
         Check (Is_Null (T), "record with a large matrix");
      exception
         when Storage_Error => Check (True, "record with a large matrix");
      end;
      T := new Table (Integer (Large), 0);
      Check (T.Data'Length (1) = Integer (Large), "record with no matrix");
      T := new Table (3, 5);
      T.Data := (others => (others => 7));
      Check (T.Data (3, 5) = 7, "record with a small matrix");
   end Tables;

begin
   Containers;
   Tables;
   Finish;
end Allocation_Size_Test;
