with Ada.Numerics.Discrete_Random;
with Ada.Numerics.Float_Random;
with Parts; use Parts;

procedure Check_Random is

   generic
      type T is (<>);
      Name : String;
   procedure Check_Range (Step : Positive);

   procedure Check_Range (Step : Positive) is

      function Number (X : T) return Long_Long_Integer is
        (Long_Long_Integer (T'Pos (X)));

      package Random is new Ada.Numerics.Discrete_Random (T);
      Gen    : Random.Generator;
      Good   : Boolean := True;
      Raised : Boolean := False;
      First  : T := T'First;
      Last   : T;
   begin
      Random.Reset (Gen, 12_345);
      loop
         Last := T'Last;
         loop
            for K in 1 .. 20 loop
               Good := Good
                 and then Random.Random (Gen, First, Last) in First .. Last;
            end loop;
            exit when Number (Last) - Number (First)
              < Long_Long_Integer (Step);
            Last := T'Val (T'Pos (Last) - Step);
         end loop;
         Good := Good and then Random.Random (Gen, First, First) = First;
         exit when Number (T'Last) - Number (First)
           < Long_Long_Integer (Step);
         First := T'Val (T'Pos (First) + Step);
      end loop;
      Check (Good, "Discrete_Random, " & Name);

      if T'First /= T'Last then
         begin
            Good := Random.Random (Gen, T'Last, T'First) in T;
         exception
            when Constraint_Error =>
               Raised := True;
         end;
         Check (Raised, "Discrete_Random, " & Name & ", First > Last");
      end if;

      declare
         State : Random.State;
      begin
         Random.Save (Gen, State);
         declare
            Text : constant String := Random.Image (State);
         begin
            Check
              (Text'First = 1 and then Text'Last = Random.Max_Image_Width,
               "Discrete_Random.Image, " & Name);
         end;
      end;
   end Check_Range;

   type Small is range -5 .. 7;
   type Large is mod 2 ** 64;
   procedure Check_Small is new Check_Range (Small, "small");
   procedure Check_Boolean is new Check_Range (Boolean, "Boolean");
   procedure Check_Character is new Check_Range (Character, "Character");
   procedure Check_Integer is new Check_Range (Integer, "Integer");

   Gen   : Ada.Numerics.Float_Random.Generator;
   State : Ada.Numerics.Float_Random.State;

begin
   Check_Small (1);
   Check_Boolean (1);
   Check_Character (51);
   Check_Integer (Integer'Last / 4);

   declare
      package Random is new Ada.Numerics.Discrete_Random (Large);
      G    : Random.Generator;
      Good : Boolean := True;
   begin
      --  No range from below 2 ** 63 to above: GNAT-LLVM compares the bounds
      --  of the subtype in the body as signed numbers, and it is an exception.

      for K in 0 .. 62 loop
         Good := Good
           and then Random.Random (G, 5, 5 + 2 ** K) in 5 .. 5 + 2 ** K
           and then Random.Random (G, Large'Last - 2 ** K, Large'Last)
                      in Large'Last - 2 ** K .. Large'Last;
      end loop;
      Check (Good, "Discrete_Random, 64 bits");
   end;

   Ada.Numerics.Float_Random.Save (Gen, State);
   declare
      Text : constant String := Ada.Numerics.Float_Random.Image (State);
   begin
      Check
        (Text'First = 1
           and then Text'Last = Ada.Numerics.Float_Random.Max_Image_Width,
         "Float_Random.Image");
   end;
end Check_Random;
