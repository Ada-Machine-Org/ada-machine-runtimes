package body Buffers_Client with SPARK_Mode is

   ----------
   -- Load --
   ----------

   procedure Load (Percent : out Natural) is
      Held : constant Natural := Queue.Extent;
   begin
      pragma Assert (Held in 0 .. 8);
      Percent := Held * 100 / 8;
   end Load;

   ----------
   -- Give --
   ----------

   procedure Give is
   begin
      Free.Release;
      Lock.Release;
   end Give;

end Buffers_Client;
