with Interfaces;    use Interfaces;
with System.Console;
with System.Text_IO;
with Checks;        use Checks;
with Console_FIFO;  use Console_FIFO;
with Heap_Contracts;
with Rts_Config;

procedure Contracts_Own_Test is

   --  The results are written to the console too, so all of it is tried
   --  before the first of them. The simulator may take text at any time;
   --  what is checked here holds nevertheless.

   Input_Room : constant Natural :=
     (if Rts_Config.Console_Input_Size = 0 then 0
      else Integer'Max (Rts_Config.Console_Input_Size, 2) - 1);

   Capacity_Good  : Boolean;
   Available_Good : Boolean := True;
   Bounds_Good    : Boolean := True;
   Text_Good      : Boolean := True;
   Empty_Good     : Boolean := True;
   Dropped_Good   : Boolean := True;
   Feed_Good      : Boolean := True;
   Get_Good       : Boolean := True;
   Service_Good   : Boolean := True;

   Input_Used : Natural := 0;

   function Letter (N : Natural) return Byte is
     (Byte (Character'Pos ('a') + N mod 26));

   procedure Try_Read (First, Last : Integer);
   --  Reads into an array with these bounds, which may be empty

   --------------
   -- Try_Read --
   --------------

   procedure Try_Read (First, Last : Integer) is
      Data  : Byte_Array (First .. Last) := (others => 0);
      Stop  : Integer;
      Count : Integer;
   begin
      Read (Data, Stop);
      Count := Stop - First + 1;

      Bounds_Good := Bounds_Good
        and then Count >= 0
        and then (if Last < First then Count = 0
                  else Stop <= Last)
        and then Count <= Capacity;

      --  The bytes are neighbours in the text that was written

      for J in First .. Stop loop
         Text_Good := Text_Good and then Data (J) in Letter (0) .. Letter (25)
           and then (J = First
                     or else Data (J) = Data (J - 1) + 1
                     or else (Data (J) = Letter (0)
                              and then Data (J - 1) = Letter (25)));
      end loop;
      for J in Integer'Max (First, Stop + 1) .. Last loop
         Text_Good := Text_Good and then Data (J) = 0;
      end loop;
   end Try_Read;

   Accepted : Boolean;
   Found    : Boolean;
   Item     : Character;
begin
   Capacity_Good := Capacity =
     (if Rts_Config.Console_Size = 0 then 0
      elsif Rts_Config.Console_Size = 1 then 1
      else Rts_Config.Console_Size - 1);

   --  Output, up to more than fits

   for J in 1 .. Integer'Min (Capacity + 5, 2_000) loop
      System.Console.Put (Character'Val (Letter (J)));
      Available_Good := Available_Good
        and then Available <= Integer'Min (J, Capacity);
   end loop;

   Try_Read (1, 0);
   Try_Read (0, -1);
   Try_Read (0, 0);
   Try_Read (7, 2);
   Try_Read (Integer'Last, Integer'Last - 1);
   Try_Read (Integer'Last - 3, Integer'Last - 1);
   Try_Read (-1, -1_000);
   for Turn in 0 .. 1_000 loop
      Try_Read (Turn, Turn + Turn mod 16 - 1);
   end loop;

   --  Nothing is left

   Empty_Good := Available = 0;
   Try_Read (1, 4);

   --  The number of lost bytes stops at the largest value of an Integer

   if Integer'Size = 16 then
      --  It never decreases, so it doesn't start again at 0. A simulator that
      --  reads the buffer meanwhile may not let it come so far.

      for J in Unsigned_32 range 1 .. 140_000 loop
         declare
            Before : constant Unsigned_32 := Dropped;
         begin
            System.Console.Put ('a');
            Dropped_Good :=
              Dropped_Good and then Dropped >= Before;
         end;
      end loop;

      if Capacity = 0 then
         Dropped_Good := Dropped = 0;
      end if;

      for J in 0 .. Capacity / 16 loop
         declare
            Data : Byte_Array (1 .. 16);
            Stop : Integer;
         begin
            Read (Data, Stop);
         end;
      end loop;
   else
      Dropped_Good := (if Capacity = 0 then Dropped = 0
                       else Dropped <= 5);
   end if;

   --  Input

   Get_Good := not System.Console.Input_Ready;
   for J in 1 .. Input_Room + 3 loop
      Feed (Letter (J), Accepted);
      Feed_Good := Feed_Good and then Accepted = (J <= Input_Room);
      if Accepted then
         Input_Used := Input_Used + 1;
      end if;
   end loop;

   for J in 1 .. Input_Room + 3 loop
      Get_Good := Get_Good
        and then System.Console.Input_Ready = (J <= Input_Room);
      System.Console.Try_Get (Item, Found);
      Get_Good := Get_Good
        and then Found = (J <= Input_Room)
        and then Item = (if J <= Input_Room then Character'Val (Letter (J))
                         else ASCII.NUL);
   end loop;

   --  The same through System.Text_IO

   Feed (Character'Pos ('x'), Accepted);
   Service_Good := System.Text_IO.Is_Tx_Ready
     and then not System.Text_IO.Use_Cr_Lf_For_New_Line
     and then System.Text_IO.Is_Rx_Ready = (Input_Room > 0);
   Item := System.Text_IO.Get;
   Service_Good := Service_Good
     and then Item = (if Input_Room > 0 then 'x' else ASCII.NUL)
     and then not System.Text_IO.Is_Rx_Ready;

   Check (Capacity_Good,  "Capacity");
   Check (Available_Good, "Available");
   Check (Bounds_Good,    "Read: Last");
   Check (Text_Good,      "Read: contents");
   Check (Empty_Good,     "Read: nothing is left");
   Check (Dropped_Good,   "Dropped");
   Check (Feed_Good and then Input_Used = Input_Room, "Feed");
   Check (Get_Good,       "Input_Ready and Try_Get");
   Check (Service_Good,   "System.Text_IO");
   Heap_Contracts.Run;
   Finish;
end Contracts_Own_Test;
