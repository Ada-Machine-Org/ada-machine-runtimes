--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

package body System.Heap_Blocks
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost          => Ignore,
                            Pre            => Ignore,
                            Post           => Ignore,
                            Assert         => Ignore,
                            Loop_Invariant => Ignore,
                            Loop_Variant   => Ignore);

   subtype U32 is Interfaces.Unsigned_32;

   No_Mark : constant := 0;
   --  Of a header that has become part of a larger block

   ------------
   -- Lemmas --
   ------------

   procedure Lemma_Frame (A, B : Blocks; From, To : Count)
     with Ghost, Global => null, Always_Terminates,
          Pre  => Same_Bounds (A, B)
                    and then From <= To and then To <= A'Last + 1
                    and then Leads (A, From, To)
                    and then
                      (for all J in A'Range =>
                         (if J >= From and then J < To
                          then Length (B, J) = Length (A, J))),
          Post => Leads (B, From, To),
          Subprogram_Variant => (Increases => From);
   --  A way depends only on the lengths between its ends

   procedure Lemma_Join (Mem : Blocks; X, Y, Z : Count)
     with Ghost, Global => null, Always_Terminates,
          Pre  => Is_Heap (Mem)
                    and then X <= Y and then Y <= Z
                    and then Z <= Mem'Last + 1
                    and then Leads (Mem, X, Y) and then Leads (Mem, Y, Z),
          Post => Leads (Mem, X, Z),
          Subprogram_Variant => (Increases => X);

   procedure Lemma_Rest (Mem : Blocks; X, Y, Z : Count)
     with Ghost, Global => null, Always_Terminates,
          Pre  => Is_Heap (Mem)
                    and then X <= Y and then Y <= Z
                    and then Z <= Mem'Last + 1
                    and then Leads (Mem, X, Y) and then Leads (Mem, X, Z),
          Post => Leads (Mem, Y, Z),
          Subprogram_Variant => (Increases => X);
   --  There is only one way

   procedure Lemma_Replace (Old, Now : Blocks; P, Q : Count)
     with Ghost, Global => null, Always_Terminates,
          Pre  => Is_Sound (Old)
                    and then Same_Bounds (Old, Now)
                    and then P < Q and then Q <= Old'Last + 1
                    and then Leads (Old, 0, P)
                    and then Leads (Old, P, Q)
                    and then Leads (Now, P, Q)
                    and then
                      (for all J in Old'Range =>
                         (if J < P or else J >= Q then Now (J) = Old (J)))
                    and then
                      (for all J in Old'Range =>
                         (if J >= P and then J < Q
                            and then Leads (Old, P, J)
                          then not In_Use (Old, J))),
          Post => Is_Sound (Now)
                    and then Leads (Now, 0, P)
                    and then Leads (Now, Q, Now'Last + 1)
                    and then Keeps (Old, Now);
   --  Vacant blocks may be divided in another way

   procedure Lemma_Release (Old, Now : Blocks; P : Index)
     with Ghost, Global => null, Always_Terminates,
          Pre  => Same_Bounds (Old, Now)
                    and then P <= Old'Last
                    and then
                      (for all J in Old'Range =>
                         Length (Now, J) = Length (Old, J)
                           and then (if J /= P then Now (J) = Old (J))),
          Post => (if Is_Sound (Old) and then Is_Used (Old, P) then
                     Is_Sound (Now)
                       and then Is_Block (Now, P)
                       and then Keeps (Old, Now, P));

   procedure Lemma_Then (A, B, C : Blocks)
     with Ghost, Global => null, Always_Terminates,
          Pre  => Same_Bounds (A, B) and then Same_Bounds (B, C)
                    and then Keeps (A, B) and then Keeps (B, C),
          Post => Keeps (A, C);

   procedure Lemma_Frame (A, B : Blocks; From, To : Count) is
   begin
      if From < To then
         Lemma_Frame (A, B, From + Length (A, From), To);
      end if;
   end Lemma_Frame;

   procedure Lemma_Join (Mem : Blocks; X, Y, Z : Count) is
   begin
      if X < Y then
         Lemma_Join (Mem, X + Length (Mem, X), Y, Z);
      end if;
   end Lemma_Join;

   procedure Lemma_Rest (Mem : Blocks; X, Y, Z : Count) is
   begin
      if X < Y then
         Lemma_Rest (Mem, X + Length (Mem, X), Y, Z);
      end if;
   end Lemma_Rest;

   procedure Lemma_Replace (Old, Now : Blocks; P, Q : Count) is

      procedure Lemma_One (I : Index)
        with Ghost, Global => (Input => (Old, Now, P, Q)), Always_Terminates,
             Pre  => I <= Old'Last
                       and then Is_Sound (Old)
                       and then Same_Bounds (Old, Now)
                       and then P < Q and then Q <= Old'Last + 1
                       and then Is_Used (Old, I)
                       and then Leads (Old, 0, P)
                       and then Leads (Old, 0, Q)
                       and then Leads (Now, 0, P)
                       and then Leads (Now, 0, Q)
                       and then
                         (for all J in Old'Range =>
                            (if J < P or else J >= Q
                             then Now (J) = Old (J)))
                       and then
                         (for all J in Old'Range =>
                            (if J >= P and then J < Q
                               and then Leads (Old, P, J)
                             then not In_Use (Old, J))),
             Post => Is_Used (Now, I)
                       and then
                         (for all J in I .. I + Length (Old, I) - 1 =>
                            Now (J) = Old (J));

      procedure Lemma_One (I : Index) is
      begin
         if I < P then
            Lemma_Frame (Old, Now, 0, I);
            Lemma_Rest (Old, 0, I, P);
            pragma Assert (I + Length (Old, I) <= P);
         elsif I >= Q then
            Lemma_Rest (Old, 0, Q, I);
            Lemma_Frame (Old, Now, Q, I);
            Lemma_Join (Now, 0, Q, I);
         else
            Lemma_Rest (Old, 0, P, I);
            pragma Assert (False);
         end if;
         pragma Assert (Now (I) = Old (I));
      end Lemma_One;

   begin
      Lemma_Frame (Old, Now, 0, P);
      Lemma_Join (Old, 0, P, Q);
      Lemma_Join (Now, 0, P, Q);
      Lemma_Rest (Old, 0, Q, Old'Last + 1);
      Lemma_Frame (Old, Now, Q, Old'Last + 1);
      Lemma_Join (Now, 0, Q, Now'Last + 1);
      for I in Old'Range loop
         if Is_Used (Old, I) then
            Lemma_One (I);
         end if;
         pragma Loop_Invariant
           (for all K in Old'First .. I =>
              (if Is_Used (Old, K) then
                 Is_Used (Now, K)
                   and then
                 (for all J in K .. K + Length (Old, K) - 1 =>
                    Now (J) = Old (J))));
      end loop;
   end Lemma_Replace;

   procedure Lemma_Release (Old, Now : Blocks; P : Index) is
   begin
      if not Is_Sound (Old) or else not Is_Used (Old, P) then
         return;
      end if;

      Lemma_Frame (Old, Now, 0, P);
      Lemma_Frame (Old, Now, 0, Old'Last + 1);
      for I in Old'Range loop
         if I /= P and then Is_Used (Old, I) then
            Lemma_Frame (Old, Now, 0, I);
            if I < P then
               Lemma_Rest (Old, 0, I, P);
               pragma Assert (I + Length (Old, I) <= P);
            end if;
         end if;
         pragma Loop_Invariant
           (for all K in Old'First .. I =>
              (if K /= P and then Is_Used (Old, K) then
                 Is_Used (Now, K)
                   and then
                 (for all J in K .. K + Length (Old, K) - 1 =>
                    Now (J) = Old (J))));
      end loop;
   end Lemma_Release;

   procedure Lemma_Then (A, B, C : Blocks) is
   begin
      for I in A'Range loop
         if Is_Used (A, I) then
            pragma Assert (Is_Used (B, I));
            pragma Assert (B (I) = A (I));
            pragma Assert (Length (B, I) = Length (A, I));
            pragma Assert (Is_Used (C, I));
            pragma Assert
              (for all J in I .. I + Length (A, I) - 1 => C (J) = B (J));
         end if;
         pragma Loop_Invariant
           (for all K in A'First .. I =>
              (if Is_Used (A, K) then
                 Is_Used (C, K)
                   and then
                 (for all J in K .. K + Length (A, K) - 1 =>
                    C (J) = A (J))));
      end loop;
   end Lemma_Then;

   ------------
   -- Format --
   ------------

   procedure Format (Mem : in out Blocks) is
   begin
      Mem (0) := (Length => U32 (Mem'Last) + 1, Mark => Vacant_Mark);
      pragma Assert (Length (Mem, 0) = Mem'Last + 1);
      pragma Assert (Leads (Mem, Mem'Last + 1, Mem'Last + 1));
   end Format;

   --------------
   -- Allocate --
   --------------

   procedure Allocate
     (Mem    : in out Blocks;
      Needed : Count;
      Result : out Count)
   is
      procedure Absorb (P, Next : Index)
        with Pre  => Is_Sound (Mem)
                       and then Is_Block (Mem, P)
                       and then not In_Use (Mem, P)
                       and then Next = P + Length (Mem, P)
                       and then Is_Block (Mem, Next)
                       and then not In_Use (Mem, Next),
             Post => Is_Sound (Mem)
                       and then Is_Block (Mem, P)
                       and then not In_Use (Mem, P)
                       and then Length (Mem, P)
                                  = Length (Mem'Old, P)
                                      + Length (Mem'Old, Next)
                       and then Keeps (Mem'Old, Mem),
             Always_Terminates;
      --  Adds the vacant block Next to the vacant block P before it

      procedure Take (P : Index)
        with Pre  => Is_Sound (Mem)
                       and then Is_Block (Mem, P)
                       and then not In_Use (Mem, P)
                       and then Needed in 1 .. Length (Mem, P),
             Post => Is_Sound (Mem)
                       and then Is_Used (Mem, P)
                       and then Length (Mem, P) = Needed
                       and then Keeps (Mem'Old, Mem),
             Always_Terminates;
      --  Uses the first units of the vacant block P; the rest stays vacant

      ------------
      -- Absorb --
      ------------

      procedure Absorb (P, Next : Index) is
         Before : constant Blocks := Mem with Ghost;
         Total  : constant Count := Length (Mem, P) + Length (Mem, Next);
      begin
         Lemma_Rest (Mem, 0, Next, Mem'Last + 1);
         Mem (P)    := (Length => U32 (Total), Mark => Vacant_Mark);
         Mem (Next) := (Length => 0, Mark => No_Mark);
         Lemma_Replace (Before, Mem, P, P + Total);
      end Absorb;

      ----------
      -- Take --
      ----------

      procedure Take (P : Index) is
         Before : constant Blocks := Mem with Ghost;
         Total  : constant Count := Length (Mem, P);
      begin
         if Total > Needed then
            Mem (P + Needed) :=
              (Length => U32 (Total - Needed), Mark => Vacant_Mark);
         end if;
         Mem (P) := (Length => U32 (Needed), Mark => Used_Mark);
         Lemma_Replace (Before, Mem, P, P + Total);
      end Take;

      Before : constant Blocks := Mem with Ghost;
      P      : Count := 0;
      Size   : Count;
   begin
      Result := Mem'Last + 1;
      while P <= Mem'Last loop
         pragma Loop_Invariant (Is_Sound (Mem));
         pragma Loop_Invariant (Is_Block (Mem, P));
         pragma Loop_Invariant (Keeps (Before, Mem));
         pragma Loop_Invariant (Result = Mem'Last + 1);
         pragma Loop_Variant (Increases => P);

         Lemma_Rest (Mem, 0, P, Mem'Last + 1);
         Size := Length (Mem, P);
         exit when Size = 0;   --  a program has overwritten the header

         if not In_Use (Mem, P) then
            while Size < Needed and then Size <= Mem'Last - P loop
               pragma Loop_Invariant (Is_Sound (Mem));
               pragma Loop_Invariant (Is_Block (Mem, P));
               pragma Loop_Invariant (not In_Use (Mem, P));
               pragma Loop_Invariant (Size = Length (Mem, P) and Size /= 0);
               pragma Loop_Invariant (Keeps (Before, Mem));
               pragma Loop_Variant (Increases => Size);

               exit when In_Use (Mem, P + Size)
                 or else Length (Mem, P + Size) = 0;
               Lemma_Join (Mem, 0, P, P + Size);
               declare
                  Last : constant Blocks := Mem with Ghost;
               begin
                  Absorb (P, P + Size);
                  Lemma_Then (Before, Last, Mem);
               end;
               Size := Length (Mem, P);
            end loop;

            if Size >= Needed then
               declare
                  Last : constant Blocks := Mem with Ghost;
               begin
                  Take (P);
                  Lemma_Then (Before, Last, Mem);
               end;
               Result := P;
               exit;
            end if;
         end if;

         Lemma_Join (Mem, 0, P, P + Size);
         P := P + Size;
      end loop;
   end Allocate;

   -------------
   -- Release --
   -------------

   procedure Release
     (Mem     : in out Blocks;
      At_Unit : Count;
      Done    : out Boolean)
   is
      Before : constant Blocks := Mem with Ghost;
   begin
      Done := At_Unit <= Mem'Last and then In_Use (Mem, At_Unit);
      if Done then
         Mem (At_Unit).Mark := Vacant_Mark;
         Lemma_Release (Before, Mem, At_Unit);
      end if;
   end Release;

end System.Heap_Blocks;
