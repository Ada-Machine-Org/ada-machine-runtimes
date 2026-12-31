--  A recursion that ends in an exception and passes it on in several ways

with Ada.Finalization;

package Climbing is

   type Journal is limited record
      Handlers  : Natural := 0;   --  that have run
      Finalized : Natural := 0;   --  controlled objects
      Wrong     : Natural := 0;   --  frames whose variables have changed
   end record;

   function Survived
     (Level : Natural; Seed : Integer; Good : in out Natural) return Boolean;
   --  Climbs Level calls deep, where Lost is raised. True if it arrives here,
   --  and if all frames on the way have found their variables as they were.
   --  Good is then one more.

private

   type Guard (Log : not null access Journal) is
     new Ada.Finalization.Limited_Controlled with null record;

   overriding procedure Finalize (Object : in out Guard);

end Climbing;
