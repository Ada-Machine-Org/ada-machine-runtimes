--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Every state of buffers of a few sizes, semaphores, and times that do not
--  exist

with Ada.Real_Time; use Ada.Real_Time;
with Checks;        use Checks;
with Shared;        use Shared;

procedure Contracts_Buffers_Test is

   procedure Check_Buffer (B : in out Buffers.Bounded_Buffer);
   --  Fills and empties a buffer to each extent, from each start in the ring

   ------------------
   -- Check_Buffer --
   ------------------

   procedure Check_Buffer (B : in out Buffers.Bounded_Buffer) is
      Capacity : Positive renames B.Capacity;

      Good : Boolean := True;
      Next : Integer := 0;
      Item : Integer;

      procedure Look (Extent : Natural);

      procedure Look (Extent : Natural) is
      begin
         Good := Good
           and then B.Extent = Extent and then B.Extent <= Capacity
           and then B.Empty = (Extent = 0)
           and then B.Full = (Extent = Capacity);
      end Look;

   begin
      Look (0);
      for Start in 1 .. Capacity loop
         for Extent in 1 .. Capacity loop
            for I in 1 .. Extent loop
               B.Insert (Next + I);
               Look (I);
            end loop;
            for I in 1 .. Extent loop
               B.Remove (Item);
               Good := Good and then Item = Next + I;
               Look (Extent - I);
            end loop;
            Next := Next + Extent;

            --  Back to the same place in the ring

            for I in Extent + 1 .. Capacity loop
               B.Insert (0);
               B.Remove (Item);
            end loop;
         end loop;
         B.Insert (0);
         B.Remove (Item);
      end loop;
      Check (Good, "buffer of" & Capacity'Image);
   end Check_Buffer;

   function Is_Refused (SC : Seconds_Count; TS : Time_Span) return Boolean;
   --  Whether Time_Of raises Constraint_Error

   function Is_Refused (SC : Seconds_Count; TS : Time_Span) return Boolean is
      T : Time;
   begin
      T := Time_Of (SC, TS);
      return T < Time_First;
   exception
      when Constraint_Error => return True;
   end Is_Refused;

   Last_Second : Seconds_Count;
   Rest        : Time_Span;

begin
   --  The product of the seconds and the clock rate is more than 2**64

   Split (Time_Last, Last_Second, Rest);
   Check (Is_Refused (Last_Second + 2, Milliseconds (-1))
          and then Is_Refused (2 * Last_Second + 2, Milliseconds (-1))
          and then Is_Refused (Seconds_Count'Last, Milliseconds (-1))
          and then Is_Refused (Seconds_Count'Last, Time_Span_First)
          and then Is_Refused (0, Milliseconds (-1))
          and then not Is_Refused (Last_Second, Milliseconds (-1))
          and then not Is_Refused (1, Milliseconds (-1)),
          "too many seconds");

   Check_Buffer (One);
   Check_Buffer (Two);
   Check_Buffer (Seven);

   --  The program stops here if a semaphore gives less than it should

   Counting.Release;
   for I in 1 .. 3 loop
      Counting.Seize;
   end loop;
   Check (True, "counting semaphore");
   Binary.Seize;
   Binary.Release;
   Binary.Release;
   Binary.Seize;
   Check (True, "binary semaphore");
   Finish;
end Contracts_Buffers_Test;
