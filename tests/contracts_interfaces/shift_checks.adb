--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Checks; use Checks;

package body Shift_Checks is

   Half : constant T := T'Last / 2 + 1;

   ---------
   -- Run --
   ---------

   procedure Run (Name : String) is
      Left, Right, Signed, Rotated : Boolean := True;

      procedure Compare (V : T; Amount : Natural);
      --  The results are L, R, S, A and B

      V, L, R, S, A, B : T;

      -------------
      -- Compare --
      -------------

      procedure Compare (V : T; Amount : Natural) is
         N : Natural := Amount with Volatile;
         --  The compiler does not know the amount
      begin
         Left := Left and Shift_Left (V, N) = L;
         Right := Right and Shift_Right (V, N) = R;
         Signed := Signed and Shift_Right_Arithmetic (V, N) = S;
         Rotated := Rotated
           and Rotate_Left (V, N) = A and Rotate_Right (V, N) = B;
      end Compare;

   begin
      V := 1;
      for Round in 1 .. 8 loop
         L := V;
         R := V;
         S := V;
         A := V;
         B := V;

         --  More than the size as well: all bits are then moved out, and
         --  a rotation starts again

         for Amount in 0 .. 3 * T'Size loop
            Compare (V, Amount);
            L := L * 2;
            R := R / 2;
            S := S / 2 + (if S >= Half then Half else 0);
            A := A * 2 + A / Half;
            B := B / 2 + (B mod 2) * Half;
         end loop;

         --  The amount is not taken modulo 256 or the like. These are
         --  multiples of the size, plus 1.

         Compare (V, 256 + 1);
         Compare (V, 1024 + 1);
         Compare (V, Natural'Last - T'Size + 2);
         V := (if Round = 1 then T'Last elsif Round = 2 then Half
               else V * 5 + 77);
      end loop;
      Check (Left, "Shift_Left " & Name);
      Check (Right, "Shift_Right " & Name);
      Check (Signed, "Shift_Right_Arithmetic " & Name);
      Check (Rotated, "rotations " & Name);
   end Run;

end Shift_Checks;
