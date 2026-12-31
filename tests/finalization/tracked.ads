--  Controlled objects that write a letter when they are initialized (upper
--  case), adjusted ('+') and finalized (lower case)

with Ada.Finalization;

package Tracked is

   function Log return String;
   procedure Clear;

   type Guard (Name : Character) is
     new Ada.Finalization.Limited_Controlled with null record;
   overriding procedure Initialize (Item : in out Guard);
   overriding procedure Finalize (Item : in out Guard);

   type Value is new Ada.Finalization.Controlled with record
      Name : Character := 'V';
   end record;
   overriding procedure Adjust (Item : in out Value);
   overriding procedure Finalize (Item : in out Value);

   type Pair is limited record
      First  : Guard ('X');
      Second : Guard ('Y');
   end record;

   type Failing is new Ada.Finalization.Limited_Controlled with null record;
   overriding procedure Finalize (Item : in out Failing);
   --  Raises Constraint_Error

   type Failing_Start is
     new Ada.Finalization.Limited_Controlled with null record;
   overriding procedure Initialize (Item : in out Failing_Start);
   --  Raises Constraint_Error

end Tracked;
