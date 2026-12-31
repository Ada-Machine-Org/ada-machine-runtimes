------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--                   ADA.STRINGS.UTF_ENCODING.WIDE_STRINGS                  --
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

--  This is an Ada 2012 package defined in AI05-0137-1. It is used for encoding
--  and decoding Wide_String values using UTF encodings. Note: this package is
--  consistent with Ada 95, and may be included in Ada 95 implementations.

--  The contracts of this unit are meant for analysis only, not for run-time
--  checking. This is enforced by setting the assertion policy to Ignore. The
--  exceptions of the standard are raised as before.

--  The decoders compute the index after the last one of Item, so Item must not
--  end at the last Integer. They raise Encoding_Error for all input that is
--  not well formed; only in simple cases a precondition excludes that.

pragma Assertion_Policy (Pre  => Ignore,
                         Post => Ignore);

package Ada.Strings.UTF_Encoding.Wide_Strings is
   pragma Pure (Wide_Strings);

   --  The encoding routines take a Wide_String as input and encode the result
   --  using the specified UTF encoding method. The result includes a BOM if
   --  the Output_BOM argument is set to True. Encoding_Error is raised if an
   --  invalid character appears in the input. In particular the characters
   --  in the range 16#D800# .. 16#DFFF# are invalid because they conflict
   --  with UTF-16 surrogate encodings, and the characters 16#FFFE# and
   --  16#FFFF# are also invalid because they conflict with BOM codes.

   function Encode
     (Item          : Wide_String;
      Output_Scheme : Encoding_Scheme;
      Output_BOM    : Boolean  := False) return UTF_String
   with
     Pre  =>
       (if Output_Scheme = UTF_8
        then Item'Length <= (Natural'Last - 3) / 3
        else Item'Length <= (Natural'Last - 2) / 2
          and then
            (for all C of Item =>
               Wide_Character'Pos (C)
                 not in 16#D800# .. 16#DFFF# | 16#FFFE# .. 16#FFFF#)),
     Post =>
       Encode'Result'First = 1
         and then
           (case Output_Scheme is
              when UTF_8               =>
                Encode'Result = Encode (Item, Output_BOM),
              when UTF_16BE | UTF_16LE =>
                --  A byte order mark in Item is not copied

                Encode'Result'Last =
                  2 * (Item'Length + Boolean'Pos (Output_BOM)
                         - (if Item'Length > 0
                              and then Item (Item'First) = BOM_16 (1)
                            then 1
                            else 0)));
   --  Encode Wide_String using UTF-8, UTF-16LE or UTF-16BE encoding as
   --  specified by the Output_Scheme parameter.

   function Encode
     (Item       : Wide_String;
      Output_BOM : Boolean  := False) return UTF_8_String
   with
     Pre  => Item'Length <= (Natural'Last - 3) / 3,
     Post =>
       Encode'Result'First = 1
         and then
           Encode'Result'Last - (if Output_BOM then 3 else 0)
             in Item'Length .. 3 * Item'Length
         and then

           --  Characters of ASCII are encoded as themselves

           (if not Output_BOM
              and then
                (for all C of Item => Wide_Character'Pos (C) <= 16#7F#)
            then Encode'Result'Last = Item'Length
              and then
                (for all J in Encode'Result'Range =>
                   Wide_Character'Pos (Item (Item'First + (J - 1))) =
                     Character'Pos (Encode'Result (J))));
   --  Encode Wide_String using UTF-8 encoding

   function Encode
     (Item       : Wide_String;
      Output_BOM : Boolean  := False) return UTF_16_Wide_String
   with
     Pre  => Item'Length < Natural'Last
       and then
         (for all C of Item =>
            Wide_Character'Pos (C)
              not in 16#D800# .. 16#DFFF# | 16#FFFE# .. 16#FFFF#),
     Post =>
       Encode'Result'First = 1
         and then
           Encode'Result'Last = Item'Length + Boolean'Pos (Output_BOM)
         and then
           (if Output_BOM then Encode'Result (1) = BOM_16 (1))
         and then
           (for all J in 1 + Boolean'Pos (Output_BOM) .. Encode'Result'Last =>
              Wide_Character'Pos (Encode'Result (J)) =
                Wide_Character'Pos
                  (Item (Item'Last - (Encode'Result'Last - J))));
   --  Encode Wide_String using UTF_16 encoding

   --  The decoding routines take a UTF String as input, and return a decoded
   --  Wide_String. If the UTF String starts with a BOM that matches the
   --  encoding method, it is ignored. An incorrect BOM raises Encoding_Error.

   function Decode
     (Item         : UTF_String;
      Input_Scheme : Encoding_Scheme) return Wide_String
   with
     Pre  => Item'Last < Natural'Last,
     Post =>
       Decode'Result'First = 1
         and then
           (if Input_Scheme = UTF_8
            then Decode'Result = Decode (Item)
            else
              Decode'Result'Last
                in Integer'Max (0, Item'Length / 2 - 2) .. Item'Length / 2);
   --  The input is encoded in UTF_8, UTF_16LE or UTF_16BE as specified by the
   --  Input_Scheme parameter. It is decoded and returned as a Wide_String
   --  value. Note: a convenient form for scheme may be Encoding (UTF_String).

   function Decode
     (Item : UTF_8_String) return Wide_String
   with
     Pre  => Item'Last < Natural'Last,
     Post =>
       Decode'Result'First = 1
         and then Decode'Result'Last in 0 .. Item'Length

         --  At most 3 bytes for a character, and a byte order mark

         and then Decode'Result'Last >= (Item'Length - 1) / 3
         and then

           --  Characters of ASCII are encoded as themselves

           (if (for all C of Item => Character'Pos (C) <= 16#7F#)
            then Decode'Result'Last = Item'Length
              and then
                (for all J in Decode'Result'Range =>
                   Wide_Character'Pos (Decode'Result (J)) =
                     Character'Pos (Item (Item'First + (J - 1)))));
   --  The input is encoded in UTF-8 and returned as a Wide_String value

   function Decode
     (Item : UTF_16_Wide_String) return Wide_String
   with
     Pre  => Item'Last < Natural'Last
       and then
         (for all C of Item =>
            Wide_Character'Pos (C)
              not in 16#D800# .. 16#DFFF# | 16#FFFE# .. 16#FFFF#),
     Post =>
       Decode'Result'First = 1
         and then
           Decode'Result'Last =
             (if Item'Length > 0 and then Item (Item'First) = BOM_16 (1)
              then Item'Length - 1
              else Item'Length)
         and then
           (for all J in Decode'Result'Range =>
              Wide_Character'Pos (Decode'Result (J)) =
                Wide_Character'Pos
                  (Item (Item'Last - (Decode'Result'Last - J))));
   --  The input is encoded in UTF-16 and returned as a Wide_String value

end Ada.Strings.UTF_Encoding.Wide_Strings;
