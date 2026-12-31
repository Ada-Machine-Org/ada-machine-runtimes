with Ada.Numerics.Complex_Arrays; use Ada.Numerics.Complex_Arrays;
with Ada.Numerics.Complex_Types;  use Ada.Numerics.Complex_Types;
with Ada.Numerics.Real_Arrays;    use Ada.Numerics.Real_Arrays;
with Parts;                       use Parts;

procedure Check_Complex is

   Numbers : constant array (Positive range <>) of Float :=
     (0.0, 1.0, -1.0, 0.3, -7.5, 1.0E15, -1.0E-15, 1.2E-38, 3.0E38);

   function Is_Vector (X : Complex_Vector; First, Last : Integer)
     return Boolean is (X'First = First and then X'Last = Last);
   function Is_Matrix
     (X : Complex_Matrix; First_1, Last_1, First_2, Last_2 : Integer)
      return Boolean is
     (X'First (1) = First_1 and then X'Last (1) = Last_1
        and then X'First (2) = First_2 and then X'Last (2) = Last_2);

   Half : constant Float := Float'Last / 2.0;
   Good : Boolean := True;
   X, Y : Complex;

begin
   for A of Numbers loop
      for B of Numbers loop
         X := Compose_From_Cartesian (A, B);
         Good := Good
           and then X.Re = A and then X.Im = B
           and then Re (X) = A and then Im (X) = B
           and then +X = X
           and then -X = (-A, -B)
           and then Conjugate (X) = (A, -B);
         Set_Re (X, B);
         Good := Good and then X = (B, B);
         Set_Im (X, A);
         Good := Good and then X = (B, A);
      end loop;
   end loop;
   Check (Good, "Components");

   Good := True;
   for A of Numbers loop
      for B of Numbers loop
         X := (A, B);
         Good := Good
           and then Modulus (X) >= 0.0
           and then (if A = 0.0 then Modulus (X) = abs B)
           and then (if B = 0.0 then Modulus (X) = abs A)
           and then Argument (X) in -Ada.Numerics.Pi .. Ada.Numerics.Pi
           and then (if B > 0.0 then Argument (X) >= 0.0)
           and then (if B < 0.0 then Argument (X) <= 0.0)
           and then (if A >= 0.0
                     then abs Argument (X) <= Ada.Numerics.Pi / 2.0)
           and then (if A >= 0.0 and then B = 0.0
                     then Argument (X) = 0.0
                       and then Argument (X, 360.0) = 0.0)
           and then abs Argument (X, 360.0) <= 180.0
           and then (if A >= 0.0 then abs Argument (X, 360.0) <= 90.0)
           and then (if B > 0.0 then Argument (X, 360.0) >= 0.0)
           and then (if B < 0.0 then Argument (X, 360.0) <= 0.0);
      end loop;
   end loop;
   Check (Good, "Modulus and Argument");

   Good := True;
   for A of Numbers loop
      for B of Numbers loop
         X := (A, B);
         Y := (B, -A);
         if abs A <= Half and then abs B <= Half then
            Good := Good
              and then X + Y = (A + B, B - A)
              and then X - Y = (A - B, B + A)
              and then X + B = (A + B, B)
              and then B + X = (B + A, B)
              and then X - B = (A - B, B)
              and then B - X = (B - A, -B);
         end if;
         if abs A <= 1.0E15 and then abs B <= 1.0E15 then
            Good := Good
              and then X * B = (A * B, B * B)
              and then B * X = (B * A, B * B)
              and then (if abs B >= 1.0E-15 then X / B = (A / B, B / B));
         end if;
      end loop;
   end loop;
   Check (Good, "Arithmetic of complex numbers");

   declare
      V : Complex_Vector (3 .. 5) := ((1.0, 2.0), (3.0, -4.0), (0.0, 5.0));
      R : constant Real_Vector (-1 .. 1) := (1.0, 2.0, 3.0);
      M : Complex_Matrix (2 .. 3, 7 .. 9) :=
        ((V (3), V (4), V (5)), (V (5), V (3), V (4)));
      N : constant Real_Matrix (0 .. 1, 0 .. 2) := (others => (1.0, 2.0, 3.0));
      S : constant Complex_Matrix (2 .. 3, 5 .. 6) :=
        (((1.0, 1.0), (2.0, 0.0)), ((0.0, 3.0), (1.0, 0.0)));
      W : constant Real_Vector (3 .. 5) := (9.0, 8.0, 7.0);
   begin
      Check
        (Is_Vector (+V, 3, 5) and then +V = V
           and then Is_Vector (-V, 3, 5) and then -(-V) = V
           and then Is_Vector (Conjugate (V), 3, 5)
           and then Conjugate (V) (4) = (3.0, 4.0)
           and then Is_Vector (V + R, 3, 5) and then Is_Vector (R - V, -1, 1)
           and then Is_Vector (V + V, 3, 5) and then Is_Vector (V - V, 3, 5)
           and then Is_Vector (V * X, 3, 5)
           and then Is_Vector (2.0 * V, 3, 5)
           and then Is_Vector (V / 2.0, 3, 5)
           and then Is_Vector (Compose_From_Cartesian (R), -1, 1)
           and then Compose_From_Cartesian (R) (0) = (2.0, 0.0)
           and then Is_Vector (Compose_From_Cartesian (W, W), 3, 5)
           and then Compose_From_Cartesian (W, W) (4) = (8.0, 8.0)
           and then Is_Vector (Compose_From_Polar (R, W), -1, 1)
           and then Re (V)'First = 3 and then Re (V)'Last = 5
           and then Re (V) = (1.0, 3.0, 0.0)
           and then Im (V)'First = 3 and then Im (V) = (2.0, -4.0, 5.0)
           and then Modulus (V)'First = 3 and then Modulus (V)'Last = 5
           and then Argument (V)'First = 3 and then Argument (V)'Last = 5
           and then abs V >= 0.0,
         "Complex vectors");

      Check
        (Is_Matrix (+M, 2, 3, 7, 9) and then +M = M
           and then Is_Matrix (-M, 2, 3, 7, 9)
           and then Is_Matrix (Conjugate (M), 2, 3, 7, 9)
           and then Conjugate (M) (2, 8) = (3.0, 4.0)
           and then Is_Matrix (Transpose (M), 7, 9, 2, 3)
           and then Transpose (M) (9, 2) = M (2, 9)
           and then Is_Matrix (M + N, 2, 3, 7, 9)
           and then Is_Matrix (N - M, 0, 1, 0, 2)
           and then Is_Matrix (M * 2.0, 2, 3, 7, 9)
           and then Is_Matrix (M / X, 2, 3, 7, 9)
           and then Is_Matrix (V * R, 3, 5, -1, 1)
           and then Is_Matrix (M * Transpose (N), 2, 3, 0, 1)
           and then Is_Matrix (Transpose (M) * M, 7, 9, 7, 9)
           and then Is_Vector (M * V, 2, 3)
           and then Is_Vector (V * Transpose (M), 2, 3)
           and then Is_Vector (N * V, 0, 1)
           and then Is_Vector (M * R, 2, 3)
           and then Is_Matrix (Unit_Matrix (2, 4, -3), 4, 5, -3, -2)
           and then Is_Vector (Unit_Vector (6, 3, 5), 5, 7)
           and then Re (M)'First (1) = 2 and then Re (M)'Last (2) = 9
           and then Im (M) (2, 8) = -4.0,
         "Complex matrices");

      Check
        ((for all J in V'Range =>
            Modulus (V) (J) = Modulus (V (J))
              and then Argument (V) (J) = Argument (V (J))
              and then Argument (V, 360.0) (J) = Argument (V (J), 360.0)
              and then Complex_Vector'(V + V) (J) = V (J) + V (J)
              and then Complex_Vector'(V - V) (J) = V (J) - V (J)
              and then Complex_Vector'(W + V) (J) = W (J) + V (J)
              and then Complex_Vector'(V + W) (J) = V (J) + W (J)
              and then Complex_Vector'(W - V) (J) = W (J) - V (J)
              and then Complex_Vector'(V - W) (J) = V (J) - W (J)
              and then Complex_Vector'(3.0 * V) (J) = 3.0 * V (J)
              and then Complex_Vector'(V * 3.0) (J) = V (J) * 3.0
              and then Complex_Vector'(V / 3.0) (J) = V (J) / 3.0),
         "Each element of a complex vector");

      Check
        ((for all J in M'Range (1) =>
            (for all K in M'Range (2) =>
               Modulus (M) (J, K) = Modulus (M (J, K))
                 and then Argument (M) (J, K) = Argument (M (J, K))
                 and then Argument (M, 360.0) (J, K) =
                            Argument (M (J, K), 360.0)
                 and then Complex_Matrix'(M + M) (J, K) = M (J, K) + M (J, K)
                 and then Complex_Matrix'(M - M) (J, K) = M (J, K) - M (J, K)
                 and then Complex_Matrix'(3.0 * M) (J, K) = 3.0 * M (J, K)
                 and then Complex_Matrix'(M * 3.0) (J, K) = M (J, K) * 3.0
                 and then Complex_Matrix'(M / 3.0) (J, K) = M (J, K) / 3.0)),
         "Each element of a complex matrix");

      Check
        (Is_Matrix (Inverse (S), 5, 6, 2, 3)
           and then Is_Vector (Solve (S, V (3 .. 4)), 5, 6)
           and then Is_Matrix (Solve (S, M), 5, 6, 7, 9),
         "Complex inversion");

      Set_Re (V, R);
      Check (Im (V) = (2.0, -4.0, 5.0), "Set_Re keeps the other component");
      Set_Im (V, W);
      Check (V = ((1.0, 9.0), (2.0, 8.0), (3.0, 7.0)), "Set_Im");
      Set_Re (M, 2.0 * Re (M));
      Set_Im (M, Re (M));
      Check
        (M (2, 8) = (6.0, 6.0) and then M (3, 9) = (6.0, 6.0),
         "Set_Re and Set_Im of a matrix");
   end;

   declare
      H       : constant Complex_Matrix (4 .. 6, 4 .. 6) :=
        (((2.0, 0.0), (0.0, 1.0), (1.0, 1.0)),
         ((0.0, -1.0), (3.0, 0.0), (0.5, 0.0)),
         ((1.0, -1.0), (0.5, 0.0), (-1.0, 0.0)));
      E       : constant Real_Vector := Eigenvalues (H);
      Values  : Real_Vector (4 .. 6);
      Vectors : Complex_Matrix (4 .. 6, 4 .. 6);
   begin
      Eigensystem (H, Values, Vectors);
      Check
        (E'First = 4 and then E'Last = 6
           and then H = Conjugate (Transpose (H))
           and then E (4) >= E (5) and then E (5) >= E (6)
           and then Values (4) >= Values (5)
           and then Values (5) >= Values (6)
           and then (for all J in 4 .. 6 => abs (E (J) - Values (J)) < 1.0E-4),
         "Eigenvalues of a Hermitian matrix");
   end;
end Check_Complex;
