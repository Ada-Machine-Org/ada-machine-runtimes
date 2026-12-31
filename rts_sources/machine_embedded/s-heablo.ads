--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Heap_Blocks: the management of a heap, as a pure algorithm on an
--  array. System.Heap applies it to the memory that the linker script leaves.
--
--  The array is a sequence of blocks without gaps. The first unit of a block
--  is its header, with the length of the block and whether it is in use; the
--  others belong to the user. There is no list to maintain: giving a block
--  back only changes its header. The search for a block starts at the front,
--  takes the first that is large enough, and on its way makes one block of
--  vacant neighbours.
--
--  Proved: the sequence of blocks stays intact; what Allocate returns was
--  vacant and is large enough; neither procedure changes a unit of a block
--  that is in use, except that Release marks the one it is given. "Mem (J)"
--  for a unit J of a user has no meaning here, but the proof covers any value.
--
--  A header that a program has overwritten is noticed: the length must stay
--  within the array and the mark must be one of two values.

with Interfaces;

package System.Heap_Blocks
  with SPARK_Mode, Preelaborate
is
   pragma Assertion_Policy (Ghost => Ignore, Pre => Ignore, Post => Ignore);
   --  The contracts are for the proof. As a check at run time they are too
   --  slow, as they follow the chain of blocks for each unit, by recursion.
   --  And System.Heap has the lock here, so an exception must not leave it.

   use type Interfaces.Unsigned_32;

   Unit_Bytes : constant := Integer'Max (8, Standard'Maximum_Alignment);
   --  Size and alignment of a unit, and so of what the user gets

   type Count is range 0 .. 2 ** 28;
   subtype Index is Count range 0 .. Count'Last - 1;

   type Unit is record
      Length : Interfaces.Unsigned_32;   --  in units, with the header
      Mark   : Interfaces.Unsigned_32;
   end record
     with Size => Unit_Bytes * Storage_Unit, Alignment => Unit_Bytes;

   type Blocks is array (Index range <>) of Unit
     with Component_Size => Unit_Bytes * Storage_Unit;

   function Is_Heap (Mem : Blocks) return Boolean is
     (Mem'First = 0 and then Mem'Last >= Mem'First);

   function Length (Mem : Blocks; At_Unit : Index) return Count
     with Pre  => Is_Heap (Mem) and then At_Unit <= Mem'Last,
          Post => Length'Result <= Mem'Last - At_Unit + 1;
   --  Length of the block that begins at At_Unit; 0 if there is no valid
   --  header

   function In_Use (Mem : Blocks; At_Unit : Index) return Boolean
     with Pre  => Is_Heap (Mem) and then At_Unit <= Mem'Last;
   --  At_Unit has the header of a block that is in use

   --  Model for the proof

   function Leads (Mem : Blocks; From, To : Count) return Boolean is
     (From = To
      or else
        (From < To
         and then Length (Mem, From) /= 0
         and then Length (Mem, From) <= To - From
         and then Leads (Mem, From + Length (Mem, From), To)))
     with Ghost,
          Pre => Is_Heap (Mem) and then From <= Mem'Last + 1
                   and then To <= Mem'Last + 1,
          Subprogram_Variant => (Increases => From);
   --  From the header at From, going from block to block arrives at To

   function Is_Sound (Mem : Blocks) return Boolean is
     (Is_Heap (Mem) and then Leads (Mem, 0, Mem'Last + 1))
     with Ghost;

   function Is_Block (Mem : Blocks; At_Unit : Count) return Boolean is
     (At_Unit <= Mem'Last and then Leads (Mem, 0, At_Unit))
     with Ghost, Pre => Is_Heap (Mem);

   function Is_Used (Mem : Blocks; At_Unit : Count) return Boolean is
     (Is_Block (Mem, At_Unit) and then In_Use (Mem, At_Unit))
     with Ghost, Pre => Is_Heap (Mem);
   --  At_Unit is a block that a user has

   function Same_Bounds (A, B : Blocks) return Boolean is
     (Is_Heap (A) and then B'First = A'First and then B'Last = A'Last)
     with Ghost;

   function Keeps
     (Old, Now : Blocks; Except : Count := Count'Last) return Boolean
   is
     (for all I in Old'Range =>
        (if I /= Except and then Is_Used (Old, I) then
           Is_Used (Now, I)
             and then
           (for all J in I .. I + Length (Old, I) - 1 => Now (J) = Old (J))))
     with Ghost, Pre => Same_Bounds (Old, Now);
   --  All blocks in use, but Except, are still that, with all their units

   --  Operations

   procedure Format (Mem : in out Blocks)
     with Pre  => Is_Heap (Mem),
          Post => Is_Sound (Mem)
                    and then (for all I in Mem'Range => not Is_Used (Mem, I)),
          Always_Terminates;
   --  Makes one vacant block of all

   procedure Allocate
     (Mem    : in out Blocks;
      Needed : Count;
      Result : out Count)
     with Pre  => Is_Sound (Mem) and then Needed >= 1,
          Post => Is_Sound (Mem)
                    and then Keeps (Mem'Old, Mem)
                    and then
                      (if Result <= Mem'Last then
                         Is_Used (Mem, Result)
                           and then Length (Mem, Result) = Needed
                           and then not Is_Used (Mem'Old, Result)),
          Always_Terminates;
   --  Result is the header of a block of Needed units, or behind the end of
   --  the heap if there is none

   procedure Release
     (Mem     : in out Blocks;
      At_Unit : Count;
      Done    : out Boolean)
     with Pre  => Is_Heap (Mem),
          Post => (if not Done then Mem = Mem'Old)
                    and then
                      (if Is_Sound (Mem'Old)
                         and then Is_Used (Mem'Old, At_Unit)
                       then Done
                              and then Is_Sound (Mem)
                              and then not Is_Used (Mem, At_Unit)
                              and then Keeps (Mem'Old, Mem, At_Unit)),
          Always_Terminates;
   --  Gives back the block at At_Unit. Not Done, and nothing changed, if
   --  there is no header of a block in use, for example the second time.

private

   Used_Mark   : constant := 16#A110_CA7E#;
   Vacant_Mark : constant := 16#5AFE_F4EE#;

   function Length (Mem : Blocks; At_Unit : Index) return Count is
     (if Mem (At_Unit).Mark in Used_Mark | Vacant_Mark
        and then Mem (At_Unit).Length
                   <= Interfaces.Unsigned_32 (Mem'Last - At_Unit + 1)
      then Count (Mem (At_Unit).Length) else 0);

   function In_Use (Mem : Blocks; At_Unit : Index) return Boolean is
     (Mem (At_Unit).Mark = Used_Mark and then Length (Mem, At_Unit) /= 0);

end System.Heap_Blocks;
