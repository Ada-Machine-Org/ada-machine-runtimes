package Wait_State is
   procedure Wait (Tenths : Positive);
   --  From the end of the previous wait, so that errors do not add up and 60
   --  flashes take a minute
end Wait_State;
