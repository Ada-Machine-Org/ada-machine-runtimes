with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;   use Ada.Strings.Unbounded;
with Ada.Tags;
with Checks;                  use Checks;
with Collections;             use Collections;
with Shapes;                  use Shapes;

procedure Containers_Test is

   ----------
   -- Text --
   ----------

   procedure Text;
   procedure Text is
      Line : Unbounded_String;
      Copy : Unbounded_String;
   begin
      for I in 1 .. 20 loop
         Append (Line, Ada.Strings.Fixed.Trim (I'Image, Ada.Strings.Left));
      end loop;
      Copy := Line;
      Replace_Slice (Copy, 1, 9, "");
      Check (To_String (Line) = "1234567891011121314151617181920",
             "Unbounded_String append");
      Check (To_String (Copy) = "1011121314151617181920"
               and then Index (Line, "20") = 30,
             "Unbounded_String copy, replace, index");
      Check (Element (Line, 40) = 'x', "Index_Error");
   exception
      when Ada.Strings.Index_Error =>
         Check (True, "Index_Error");
   end Text;

   -------------
   -- Vectors --
   -------------

   procedure Vectors;
   procedure Vectors is
      List : Numbers.Vector;
      Sum  : Integer := 0;
      Good : Boolean := True;
   begin
      for I in 1 .. 100 loop
         List.Append (I * 37 mod 101);
      end loop;
      Sorting.Sort (List);
      for I in 1 .. 100 loop
         Good := Good and then List (I) = I;
      end loop;
      Check (Good, "Vectors sort");

      List.Delete (11, 90);
      declare
         procedure Add (Position : Numbers.Cursor);
         procedure Add (Position : Numbers.Cursor) is
         begin
            Sum := Sum + List (Position);
         end Add;
      begin
         List.Iterate (Add'Access);
      end;
      Check (Sum = 55, "access to a nested subprogram");
      Sum := 0;
      for Item of List loop
         Sum := Sum + Item;
      end loop;
      Check (Sum = 55, "Vectors iteration");

      begin
         for Position in List.Iterate loop
            List.Delete_First;
         end loop;
         Check (False, "tampering");
      exception
         when Program_Error =>
            Check (True, "tampering");
      end;

      Check (List (11) = 0, "Vectors index");
   exception
      when Constraint_Error =>
         Check (True, "Vectors index");
   end Vectors;

   ------------------
   -- Sets_And_Maps --
   ------------------

   procedure Sets_And_Maps;
   procedure Sets_And_Maps is
      Small, Even : Number_Sets.Set;
      Count       : Counters.Map;
      Words       : constant array (1 .. 6) of Unbounded_String :=
        (To_Unbounded_String ("ada"), To_Unbounded_String ("spark"),
         To_Unbounded_String ("ada"), To_Unbounded_String ("c"),
         To_Unbounded_String ("ada"), To_Unbounded_String ("spark"));
   begin
      for I in 1 .. 10 loop
         Small.Include (I);
         Even.Include (2 * I);
      end loop;
      Check (Number_Sets.Intersection (Small, Even).Length in 5
               and then Number_Sets.Union (Small, Even).Length in 15,
             "Ordered_Sets");

      for Word of Words loop
         if Count.Contains (Word) then
            Count (Word) := Count (Word) + 1;
         else
            Count.Insert (Word, 1);
         end if;
      end loop;
      Check (Count.Length in 3 and then Count (Words (1)) = 3
               and then Count (Words (2)) = 2,
             "Hashed_Maps");
   end Sets_And_Maps;

   -----------------
   -- Dispatching --
   -----------------

   procedure Dispatching;
   procedure Dispatching is
      type Shape_Access is access Shape'Class;
      List : constant array (1 .. 2) of Shape_Access :=
        (new Square'(Side => 3), new Box'(Side => 2, Height => 5));
      Text : Texts.Vector;
   begin
      for Item of List loop
         Text.Append (Describe (Item.all));
      end loop;
      Check (Text (1) = "square 9" and then Text (2) = "square 48",
             "dispatching, Indefinite_Vectors");
      Check (Describe_Printable (Box'(Side => 1, Height => 1)) = "<square 6>",
             "interface");
      Check (List (2).all in Box'Class and then List (1).all not in Box'Class
               and then Ada.Tags.External_Tag (List (2).all'Tag)
                          = "SHAPES.BOX",
             "membership and tag");
      Check (Box (List (1).all).Height = 0, "tag check");
   exception
      when Constraint_Error =>
         Check (True, "tag check");
   end Dispatching;

begin
   Text;
   Vectors;
   Sets_And_Maps;
   Dispatching;
   Finish;
end Containers_Test;
