with Ada.Exceptions; use Ada.Exceptions;

package body Climbing is

   Lost : exception;

   type Numbers is array (Positive range <>) of Integer;

   function Half (X : Float) return Float with No_Inline;
   function Total (Values : Numbers) return Integer with No_Inline;
   --  The compiler cannot know their results, so what they return has to be
   --  kept over a call

   procedure Climb
     (Log : not null access Journal; Level : Natural; Seed : Integer)
     with No_Inline;

   procedure Call_Below
     (P1, P2, P3, P4, P5, P6 : Integer;
      Log                    : not null access Journal;
      Level                  : Natural;
      Seed                   : Integer)
     with No_Inline;
   --  The last parameters are on the stack

   ----------
   -- Half --
   ----------

   function Half (X : Float) return Float is (X * 0.5);

   -----------
   -- Total --
   -----------

   function Total (Values : Numbers) return Integer is
      T : Integer := 0;
   begin
      for V of Values loop
         T := T + V;
      end loop;

      return T;
   end Total;

   ----------------
   -- Call_Below --
   ----------------

   procedure Call_Below
     (P1, P2, P3, P4, P5, P6 : Integer;
      Log                    : not null access Journal;
      Level                  : Natural;
      Seed                   : Integer)
   is
   begin
      if P1 + P2 + P3 + P4 + P5 + P6 = 21 then
         Climb (Log, Level, Seed);
      end if;

      Log.Wrong := Log.Wrong + 1;    --  Climb never returns
   end Call_Below;

   -----------
   -- Climb --
   -----------

   procedure Climb
     (Log : not null access Journal; Level : Natural; Seed : Integer)
   is
      A     : constant Float := Half (Float (Seed));
      B     : constant Float := Half (Float (Level));
      Local : Numbers (1 .. Level mod 5 + 1) := (others => Seed);
      Sum   : constant Integer := Total (Local);

      procedure Check;
      procedure Check is
      begin
         Log.Handlers := Log.Handlers + 1;

         if A /= Half (Float (Seed)) or else B /= Half (Float (Level))
           or else Total (Local) /= Sum + Level
         then
            Log.Wrong := Log.Wrong + 1;
         end if;
      end Check;
   begin
      Local (1) := Local (1) + Level;

      if Level = 0 then
         raise Lost with Seed'Image;
      end if;

      case Level mod 4 is
         when 0 =>
            Climb (Log, Level - 1, Seed);

         when 1 =>
            begin
               Climb (Log, Level - 1, Seed);
            exception
               when Lost | Program_Error =>
                  Check;
                  raise;
            end;

         when 2 =>
            declare
               Object : Guard (Log);
               pragma Unreferenced (Object);
            begin
               Call_Below (1, 2, 3, 4, 5, 6, Log, Level - 1, Seed);
            end;

         when others =>
            begin
               Climb (Log, Level - 1, Seed);
            exception
               when E : Lost =>
                  Check;
                  raise Program_Error with Exception_Message (E);
               when E : Program_Error =>
                  Check;
                  raise Lost with Exception_Message (E);
            end;
      end case;
   end Climb;

   --------------
   -- Finalize --
   --------------

   overriding procedure Finalize (Object : in out Guard) is
   begin
      Object.Log.Finalized := Object.Log.Finalized + 1;
   end Finalize;

   --------------
   -- Survived --
   --------------

   function Survived
     (Level : Natural; Seed : Integer; Good : in out Natural) return Boolean
   is
      Log : aliased Journal;
      X   : constant Float := Half (Float (Seed));

      Is_Right : Boolean := False;
      Handlers : Natural := 0;
   begin
      for L in 1 .. Level loop
         Handlers := Handlers + (if L mod 4 in 1 | 3 then 1 else 0);
      end loop;

      begin
         Climb (Log'Access, Level, Seed);
      exception
         when E : Lost | Program_Error =>
            Is_Right := Exception_Message (E) = Seed'Image;
      end;

      if not Is_Right
        or else Log.Wrong /= 0
        or else Log.Handlers /= Handlers
        or else Log.Finalized /= (Level + 2) / 4
        or else X /= Half (Float (Seed))
      then
         return False;
      end if;

      Good := Good + 1;
      return True;
   end Survived;

end Climbing;
