--  Many checks with one line of output for each part, because all output has
--  to fit into the buffer of the console

package Parts is

   procedure Check (Good : Boolean; Name : String);
   --  Writes only what is wrong

   procedure Finish_Part (Name : String);
   --  Writes whether all checks since the last call were good

end Parts;
