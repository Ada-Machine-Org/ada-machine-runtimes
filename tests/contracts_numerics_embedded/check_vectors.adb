with Ada.Numerics.Long_Real_Arrays;
with Ada.Numerics.Real_Arrays;
with Vector_Checks;

procedure Check_Vectors is
   package Single is
     new Vector_Checks (Float, Ada.Numerics.Real_Arrays, "Float");
   package Double is
     new Vector_Checks (Long_Float, Ada.Numerics.Long_Real_Arrays,
                        "Long_Float");
begin
   Single.Run;
   Double.Run;
end Check_Vectors;
