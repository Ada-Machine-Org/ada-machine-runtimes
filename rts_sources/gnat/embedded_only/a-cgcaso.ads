------------------------------------------------------------------------------
--                                                                          --
--                         GNAT LIBRARY COMPONENTS                          --
--                                                                          --
--              ADA.CONTAINERS.GENERIC_CONSTRAINED_ARRAY_SORT               --
--                                                                          --
--                                 S p e c                                  --
--                                                                          --
-- This specification is derived from the Ada Reference Manual for use with --
-- GNAT.  In accordance with the copyright of that document, you can freely --
-- copy and modify this specification,  provided that if you redistribute a --
-- modified version,  any changes that you have made are clearly indicated. --
--                                                                          --
------------------------------------------------------------------------------

--  Changed from the original: the contracts

generic
   type Index_Type is (<>);
   type Element_Type is private;
   type Array_Type is array (Index_Type) of Element_Type;

   with function "<" (Left, Right : Element_Type)
     return Boolean is <>;

procedure Ada.Containers.Generic_Constrained_Array_Sort
  (Container : in out Array_Type)
  with
    --  The contract is for analysis only: Static assertions are not executed,
    --  whatever the switches of the instance.

    --  "<" is a strict weak order of the elements, and "=" is reflexive

    Pre    => (Static =>
      (for all I in Container'Range =>
         Container (I) = Container (I)
           and then
             (for all J in Container'Range =>
                (if Container (I) < Container (J)
                 then not (Container (J) < Container (I))
                   and then
                     (for all K in Container'Range =>
                        Container (I) < Container (K)
                          or else Container (K) < Container (J)))))),

    --  Sorted, and no element is new or lost

    Post   => (Static =>
      (for all I in Container'Range =>
         (for all J in Container'Range =>
            (if I < J then not (Container (J) < Container (I)))))
      and then
        (for all I in Container'Range =>
           (for some J in Container'Range =>
              Container (I) = Container'Old (J)))
      and then
        (for all J in Container'Range =>
           (for some I in Container'Range =>
              Container (I) = Container'Old (J)))),
    Always_Terminates;

pragma Pure (Ada.Containers.Generic_Constrained_Array_Sort);
