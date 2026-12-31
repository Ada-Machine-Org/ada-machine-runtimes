with Ada.Real_Time;              use Ada.Real_Time;
with Ada.Unchecked_Deallocation;
with System;

package body Heap_Users is

   Rounds : constant := 300;

   type List is array (Positive range <>) of Integer;
   type List_Access is access List;
   procedure Free is new Ada.Unchecked_Deallocation (List, List_Access);

   Right : array (1 .. 3) of Boolean := (others => False)
     with Volatile_Components;
   Ready : array (1 .. 3) of Boolean := (others => False)
     with Volatile_Components;

   Started : Boolean := False with Volatile;

   task type User (Number : Positive)
     with Priority => System.Default_Priority + Number;

   One   : User (1);
   Two   : User (2);
   Three : User (3);

   task body User is
      Item : List_Access;
      Next : Time;
      Good : Boolean := True;
   begin
      while not Started loop
         delay until Clock + Milliseconds (1);
      end loop;
      Next := Clock;

      for Round in 1 .. Rounds loop
         Item := new List'(1 .. Round mod 17 + Number => Number * Round);

         --  Ends at another point of the loops of the others each time
         Next := Next + Microseconds (100 * Number);
         delay until Next;

         for Value of Item.all loop
            Good := Good and then Value = Number * Round;
         end loop;
         Free (Item);
      end loop;

      Right (Number) := Good;
      Ready (Number) := True;
      loop
         delay until Time_Last;
      end loop;
   end User;

   procedure Start is
   begin
      Started := True;
   end Start;

   function Tasks_Are_Right return Boolean is
   begin
      while not (for all R of Ready => R) loop
         delay until Clock + Milliseconds (1);
      end loop;
      return (for all R of Right => R);
   end Tasks_Are_Right;

end Heap_Users;
