with Ada.Finalization;
with Ada.Real_Time; use Ada.Real_Time;
with Ada.Text_IO;

package body Unhandled_Task is

   type Guard is new Ada.Finalization.Limited_Controlled with null record;
   overriding procedure Finalize (Item : in out Guard);

   overriding procedure Finalize (Item : in out Guard) is
      pragma Unreferenced (Item);
   begin
      Ada.Text_IO.Put_Line ("task is finalized");
   end Finalize;

   protected body Object is
      procedure Handler
        (Event : in out Ada.Real_Time.Timing_Events.Timing_Event)
      is
         pragma Unreferenced (Event);
      begin
         Ada.Text_IO.Put_Line ("an interrupt is still alive");
      end Handler;
   end Object;

   procedure Work with No_Inline;
   procedure Work is
      G : Guard;
      pragma Unreferenced (G);
   begin
      raise Lost with "from the task";
   end Work;

   task body Loser is
   begin
      delay until Clock + Milliseconds (20);
      Work;
   end Loser;

end Unhandled_Task;
