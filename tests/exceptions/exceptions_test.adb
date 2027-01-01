with Ada.Exceptions;           use Ada.Exceptions;
with Ada.Exceptions.Traceback; use Ada.Exceptions.Traceback;
with Ada.IO_Exceptions;
with Checks;                   use Checks;
with Raisers;                  use Raisers;
with Raising_Tasks;
with Shared;
with System.Storage_Elements;  use System.Storage_Elements;

procedure Exceptions_Test is

   Ignore : Integer := 0 with Volatile;

   function Hide (X : Integer) return Integer with No_Inline;
   function Hide (X : Integer) return Integer is (X);
   --  A value the compiler cannot compute in advance

   function Starts (Text, Start : String) return Boolean is
     (Text'Length >= Start'Length
        and then Text (Text'First .. Text'First + Start'Length - 1) = Start);

   function Contains (Text, Part : String) return Boolean is
     (for some I in Text'First .. Text'Last - Part'Length + 1 =>
        Text (I .. I + Part'Length - 1) = Part);

   -----------------
   -- Propagation --
   -----------------

   procedure Test_Propagation is
      Copy : Exception_Occurrence;
   begin
      Ignore := Deep (5, Hide (-7));
      Check (False, "raised");
   exception
      when E : Local_Error =>
         Check (Exception_Name (E) = "RAISERS.LOCAL_ERROR", "name");
         Check (Exception_Message (E) = "value-7", "message");
         Check (Exception_Identity (E) = Local_Error'Identity, "identity");
         Check (Survived = 0, "nothing after the raise");
         Check
           (Starts (Exception_Information (E),
                    "raised RAISERS.LOCAL_ERROR : value-7"),
            "information");
         Check (Contains (Exception_Information (E), "0x"), "traceback");
         Check
           (To_Integer (Tracebacks (E) (1)) - To_Integer (Deep'Code_Address)
              in 0 .. 511,
            "traceback begins where it was raised");
         Save_Occurrence (Copy, E);
         begin
            Reraise_Occurrence (Copy);
         exception
            when F : others =>
               Check (Exception_Message (F) = "value-7", "saved, reraised");
         end;
   end Test_Propagation;

   -------------
   -- Reraise --
   -------------

   procedure Test_Reraise is
      Steps : Natural := 0;

      procedure Middle with No_Inline;
      procedure Middle is
      begin
         Ignore := Deep (1, Hide (-1));
      exception
         when Constraint_Error =>
            Steps := Steps + 100;
         when others =>
            Steps := Steps + 1;
            raise;
      end Middle;
   begin
      Middle;
   exception
      when E : Local_Error =>
         Check (Steps = 1 and then Exception_Message (E) = "value-1",
                "reraise");
   end Test_Reraise;

   -----------------
   -- Elaboration --
   -----------------

   procedure Test_Elaboration is

      generic
         First : Integer;
      package Holder is
         Value : Integer := Deep (2, First);
      end Holder;

      procedure Instance (X : Integer) with No_Inline;
      procedure Instance (X : Integer) is
         package Local is new Holder (X);
      begin
         Ignore := Local.Value;
      end Instance;
   begin
      Instance (Hide (4));
      Check (Ignore = 6, "elaboration of a package");
      Instance (Hide (-4));
      Check (False, "elaboration raises");
   exception
      when Local_Error =>
         Check (True, "elaboration raises");
   end Test_Elaboration;

   ------------
   -- Checks --
   ------------

   procedure Test_Run_Time_Checks is

      type Kind is
        (Index, Overflow, Zero, Bounds, Null_Access, Variant, Length, Value);

      procedure Fail (What : Kind) with No_Inline;
      procedure Fail (What : Kind) is
         Items : constant List (1 .. 3) := (1, 2, 3);
         Short : List (1 .. 2);
      begin
         case What is
            when Index       => Ignore := Element (Items, Hide (4));
            when Overflow    => Ignore := Sum (Hide (Integer'Last), Hide (1));
            when Zero        => Ignore := Quotient (Hide (1), Hide (0));
            when Bounds      => Ignore := Small (Hide (-1));
            when Null_Access => Ignore := Target (null);
            when Variant     =>
               Ignore := Width_Of ((Round => True, Radius => 1));
            when Length      => Copy (Items (1 .. Hide (3)), Short);
            when Value       =>
               Ignore := Color'Pos (Name_To_Color ("Yellow"));
         end case;
      end Fail;
   begin
      for What in Kind loop
         begin
            Fail (What);
            Check (False, What'Image);
         exception
            when E : Constraint_Error =>
               Check
                 (Contains
                    (Exception_Message (E),
                     (case What is
                         when Index       => "index check failed",
                         when Overflow    => "overflow check failed",
                         when Zero        => "divide by zero",
                         when Bounds      => "range check failed",
                         when Null_Access => "access check failed",
                         when Variant     => "discriminant check failed",
                         when Length      => "length check failed",
                         when Value       => "bad input for 'Value")),
                  What'Image);
         end;
      end loop;
   end Test_Run_Time_Checks;

   ---------------
   -- Protected --
   ---------------

   procedure Test_Protected is separate;

   -----------
   -- Often --
   -----------

   procedure Test_Often is
      Caught : Natural := 0;
      X      : Long_Float := 1.0;
      Y      : Float := 2.0;
   begin
      for I in 1 .. 1_000 loop
         begin
            X := X + 0.5;
            Y := Y + 1.0;
            Ignore := Deep (2, Hide (-I));
         exception
            when Ada.IO_Exceptions.Name_Error =>
               Caught := Natural'Last;
            when Local_Error =>
               Caught := Caught + 1;
         end;
      end loop;
      Check (Caught = 1_000 and then X = 501.0 and then Y = 1_002.0,
             "1000 times");
   end Test_Often;

   Good : Boolean;
begin
   Test_Propagation;
   Test_Reraise;
   Test_Elaboration;
   Test_Run_Time_Checks;
   Test_Protected;
   Test_Often;
   Raising_Tasks.Wait_Until_Ready (Good);
   Check (Good, "in tasks");
   Check (Exception_Message (Raising_Tasks.Saved) = "value-50",
          "occurrence of a task");
   Finish;
end Exceptions_Test;
