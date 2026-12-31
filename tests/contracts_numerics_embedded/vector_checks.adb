with Parts; use Parts;

package body Vector_Checks is

   use Arrays;

   subtype R is Real'Base;
   Half : constant R := R'Last / 2.0;

   Numbers : constant Real_Vector (3 .. 14) :=
     (0.0, 1.0, -1.0, 0.3, -7.7, 1.0E15, -1.0E15, 1.0E-15, 3.0E30, -1.0E-30,
      Half, R'Last);

   generic
      with procedure Call;
   procedure Raises (What : String);

   procedure Raises (What : String) is
   begin
      Call;
      Check (False, Name & " " & What);
   exception
      when Constraint_Error =>
         Check (True, Name & " " & What);
   end Raises;

   function Is_Vector (X : Real_Vector; First, Last : Integer) return Boolean
     is (X'First = First and then X'Last = Last);
   function Is_Matrix
     (X : Real_Matrix; First_1, Last_1, First_2, Last_2 : Integer)
      return Boolean is
     (X'First (1) = First_1 and then X'Last (1) = Last_1
        and then X'First (2) = First_2 and then X'Last (2) = Last_2);

   procedure Check_Vectors;
   procedure Check_Matrices;
   procedure Check_Inversion;
   procedure Check_Exceptions;

   procedure Check_Vectors is
      N    : Real_Vector renames Numbers;
      None : constant Real_Vector (Integer'Last .. Integer'First) :=
        (others => 0.0);
      Low  : constant Real_Vector (Integer'First .. Integer'First + 1) :=
        (1.0, 2.0);
      Good : Boolean := True;
      Y    : Real_Vector (N'Range);
   begin
      for K in N'Range loop
         for J in N'Range loop
            Y (J) := N (3 + (J + K) mod 12);
         end loop;
         declare
            Sum        : constant Real_Vector := N + Y;
            Difference : constant Real_Vector := N - Y;
            Left       : constant Real_Vector := Y (K) * N;
            Right      : constant Real_Vector := N * Y (K);
            Quotient   : constant Real_Vector :=
              N / (if Y (K) = 0.0 then 1.0 else Y (K));
         begin
            Good := Good
              and then Is_Vector (Sum, 3, 14)
              and then Is_Vector (Difference, 3, 14)
              and then Is_Vector (Left, 3, 14)
              and then Is_Vector (Right, 3, 14)
              and then Is_Vector (Quotient, 3, 14);
            for J in N'Range loop
               if abs N (J) <= Half and then abs Y (J) <= Half then
                  Good := Good
                    and then Sum (J) = N (J) + Y (J)
                    and then Difference (J) = N (J) - Y (J);
               end if;
               if abs N (J) <= 1.0E15 and then abs Y (K) <= 1.0E15 then
                  Good := Good
                    and then Left (J) = N (J) * Y (K)
                    and then Right (J) = N (J) * Y (K)
                    and then (if abs Y (K) >= 1.0E-15
                              then Quotient (J) = N (J) / Y (K));
               end if;
            end loop;
         end;
      end loop;
      Check (Good, Name & " arithmetic of vectors");

      Good := Is_Vector (+N, 3, 14)
        and then Is_Vector (-N, 3, 14)
        and then Is_Vector (abs N, 3, 14);
      for J in N'Range loop
         Good := Good
           and then Real_Vector'(+N) (J) = N (J)
           and then Real_Vector'(-N) (J) = -N (J)
           and then Real_Vector'(abs N) (J) = abs N (J);
      end loop;
      Check (Good, Name & " unary operators");

      Check
        (R'(None * None) = 0.0
           and then R'(abs None) >= 0.0
           and then R'(abs N (3 .. 6)) >= 0.0
           and then Is_Vector (None + None, Integer'Last, Integer'First)
           and then Is_Vector (2.0 * None, Integer'Last, Integer'First)
           and then Is_Vector (Low + N (3 .. 4), Low'First, Low'Last)
           and then Is_Vector (N (3 .. 4) + Low, 3, 4)
           and then Real_Vector'(Low + N (3 .. 4)) = (1.0, 3.0),
         Name & " vectors with unusual bounds");

      Good := True;
      for First in -2 .. 2 loop
         for Order in 1 .. 4 loop
            for Index in First .. First + Order - 1 loop
               declare
                  U : constant Real_Vector :=
                    Unit_Vector (Index, Order, First);
               begin
                  Good := Good
                    and then Is_Vector (U, First, First + Order - 1)
                    and then (for all J in U'Range =>
                                U (J) = (if J = Index then 1.0 else 0.0));
               end;
            end loop;
         end loop;
      end loop;
      Check
        (Good
           and then Is_Vector
             (Unit_Vector (Integer'Last, 2, Integer'Last - 1),
              Integer'Last - 1, Integer'Last),
         Name & " Unit_Vector");
   end Check_Vectors;

   procedure Check_Matrices is
      A : Real_Matrix (2 .. 4, -1 .. 0);
      B : Real_Matrix (2 .. 4, -1 .. 0);
      C : constant Real_Matrix (5 .. 6, 8 .. 11) :=
        (others => (1.0, 2.0, 3.0, 4.0));
      V : constant Real_Vector (3 .. 4) := (2.0, -5.0);

      Good : Boolean := True;
   begin
      for J in A'Range (1) loop
         for K in A'Range (2) loop
            A (J, K) := R (J) + R (K) / 3.0;
            B (J, K) := R (J) - R (K) / 7.0;
         end loop;
      end loop;

      Check
        (Is_Matrix (+A, 2, 4, -1, 0)
           and then Is_Matrix (-A, 2, 4, -1, 0)
           and then Is_Matrix (abs A, 2, 4, -1, 0)
           and then Is_Matrix (A + B, 2, 4, -1, 0)
           and then Is_Matrix (A - B, 2, 4, -1, 0)
           and then Is_Matrix (2.5 * A, 2, 4, -1, 0)
           and then Is_Matrix (A * 2.5, 2, 4, -1, 0)
           and then Is_Matrix (A / 2.5, 2, 4, -1, 0)
           and then Is_Matrix (A * C, 2, 4, 8, 11)
           and then Is_Matrix (V * V, 3, 4, 3, 4)
           and then Is_Vector (A * V, 2, 4)
           and then Is_Vector (V * C, 8, 11)
           and then Is_Matrix (Transpose (A), -1, 0, 2, 4)
           and then Is_Matrix (Unit_Matrix (3, 7, -9), 7, 9, -9, -7),
         Name & " bounds of matrices");

      for J in A'Range (1) loop
         for K in A'Range (2) loop
            Good := Good
              and then Real_Matrix'(+A) (J, K) = A (J, K)
              and then Real_Matrix'(-A) (J, K) = -A (J, K)
              and then Real_Matrix'(abs A) (J, K) = abs A (J, K)
              and then Real_Matrix'(A + B) (J, K) = A (J, K) + B (J, K)
              and then Real_Matrix'(A - B) (J, K) = A (J, K) - B (J, K)
              and then Real_Matrix'(2.5 * A) (J, K) = 2.5 * A (J, K)
              and then Real_Matrix'(A * 2.5) (J, K) = A (J, K) * 2.5
              and then Real_Matrix'(A / 2.5) (J, K) = A (J, K) / 2.5
              and then Transpose (A) (K, J) = A (J, K);
         end loop;
      end loop;
      for J in V'Range loop
         for K in V'Range loop
            Good := Good
              and then Real_Matrix'(V * V) (J, K) = V (J) * V (K);
         end loop;
      end loop;
      for J in 0 .. 2 loop
         for K in 0 .. 2 loop
            Good := Good
              and then Unit_Matrix (3, 7, -9) (7 + J, K - 9) =
                         (if J = K then 1.0 else 0.0);
         end loop;
      end loop;
      Check (Good, Name & " elements of matrices");
   end Check_Matrices;

   procedure Check_Inversion is
      A       : constant Real_Matrix (1 .. 3, 5 .. 7) :=
        ((2.0, 1.0, 0.5), (1.0, -3.0, 0.25), (0.5, 0.25, 4.0));
      X       : constant Real_Vector (-4 .. -2) := (1.0, 2.0, 3.0);
      Y       : constant Real_Matrix (4 .. 6, 1 .. 1) :=
        ((1 => 1.0), (1 => 2.0), (1 => 3.0));
      E       : constant Real_Vector := Eigenvalues (A);
      Values  : Real_Vector (7 .. 9);
      Vectors : Real_Matrix (2 .. 4, 0 .. 2);
   begin
      Check
        (Is_Vector (Solve (A, X), 5, 7)
           and then Is_Matrix (Solve (A, Y), 5, 7, 1, 1)
           and then Is_Matrix (Inverse (A), 5, 7, 1, 3)
           and then abs (Determinant (A) + 27.875) < 1.0,
         Name & " Solve and Inverse");

      Eigensystem (A, Values, Vectors);
      Check
        (Is_Vector (E, 1, 3)
           and then E (1) >= E (2) and then E (2) >= E (3)
           and then Values (7) >= Values (8)
           and then Values (8) >= Values (9),
         Name & " eigenvalues in descending order");
   end Check_Inversion;

   --  Where the body raises an exception, there is a precondition

   procedure Check_Exceptions is
      V2 : constant Real_Vector (1 .. 2) := (1.0, 2.0);
      V3 : constant Real_Vector (1 .. 3) := (1.0, 2.0, 3.0);
      M  : constant Real_Matrix (1 .. 2, 1 .. 3) :=
        (others => (1.0, 2.0, 3.0));
      Z  : R := 0.0;

      procedure Sum;
      procedure Product;
      procedure Matrix_Product;
      procedure Matrix_Vector;
      procedure Not_Square;
      procedure Not_Symmetric;
      procedure Unit;

      procedure Sum is
      begin
         Z := Real_Vector'(V2 + V3) (1);
      end Sum;

      procedure Product is
      begin
         Z := V2 * V3;
      end Product;

      procedure Matrix_Product is
      begin
         Z := Real_Matrix'(M * M) (1, 1);
      end Matrix_Product;

      procedure Matrix_Vector is
      begin
         Z := Real_Vector'(M * V2) (1);
      end Matrix_Vector;

      procedure Not_Square is
      begin
         Z := Inverse (M) (1, 1);
      end Not_Square;

      procedure Not_Symmetric is
      begin
         Z := Eigenvalues (((1.0, 2.0), (3.0, 4.0))) (1);
      end Not_Symmetric;

      procedure Unit is
      begin
         Z := Unit_Vector (4, 3) (1);
      end Unit;

      procedure Check_1 is new Raises (Sum);
      procedure Check_2 is new Raises (Product);
      procedure Check_3 is new Raises (Matrix_Product);
      procedure Check_4 is new Raises (Matrix_Vector);
      procedure Check_5 is new Raises (Not_Square);
      procedure Check_6 is new Raises (Not_Symmetric);
      procedure Check_7 is new Raises (Unit);
   begin
      Check_1 ("sum of vectors of different length");
      Check_2 ("product of vectors of different length");
      Check_3 ("product of matrices that do not match");
      Check_4 ("product of a matrix and a vector that do not match");
      Check_5 ("inverse of a matrix that is not square");
      Check_6 ("eigenvalues of a matrix that is not symmetric");
      Check_7 ("unit vector with an index outside");
      Check (Z = 0.0, Name & " no result");
   end Check_Exceptions;

   procedure Run is
   begin
      Check_Vectors;
      Check_Matrices;
      Check_Inversion;
      Check_Exceptions;
   end Run;

end Vector_Checks;
