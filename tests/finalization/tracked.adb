with Ada.Characters.Handling; use Ada.Characters.Handling;

package body Tracked is

   Text : String (1 .. 80);
   Last : Natural := 0;

   procedure Add (C : Character);

   procedure Add (C : Character) is
   begin
      if Last < Text'Last then
         Last := Last + 1;
         Text (Last) := C;
      end if;
   end Add;

   function Log return String is (Text (1 .. Last));

   procedure Clear is
   begin
      Last := 0;
   end Clear;

   overriding procedure Initialize (Item : in out Guard) is
   begin
      Add (To_Upper (Item.Name));
   end Initialize;

   overriding procedure Finalize (Item : in out Guard) is
   begin
      Add (To_Lower (Item.Name));
   end Finalize;

   overriding procedure Adjust (Item : in out Value) is
      pragma Unreferenced (Item);
   begin
      Add ('+');
   end Adjust;

   overriding procedure Finalize (Item : in out Value) is
   begin
      Add (To_Lower (Item.Name));
   end Finalize;

   overriding procedure Finalize (Item : in out Failing) is
   begin
      Add ('!');
      raise Constraint_Error with "in Finalize";
   end Finalize;

   overriding procedure Initialize (Item : in out Failing_Start) is
   begin
      Add ('?');
      raise Constraint_Error with "in Initialize";
   end Initialize;

end Tracked;
