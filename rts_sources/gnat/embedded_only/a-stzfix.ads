------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUN-TIME COMPONENTS                         --
--                                                                          --
--          A D A . S T R I N G S . W I D E _ W I D E _ F I X E D           --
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

--  The contracts of this unit are meant for analysis only, not for run-time
--  checking. This is enforced by setting the assertion policy to Ignore. The
--  exceptions of the standard are raised as before.

pragma Assertion_Policy (Pre  => Ignore,
                         Post => Ignore);

with Ada.Strings.Wide_Wide_Maps;

package Ada.Strings.Wide_Wide_Fixed is
   pragma Preelaborate;

   ------------------------------------------------------------------------
   -- Copy Procedure for Wide_Wide_Strings of Possibly Different Lengths --
   ------------------------------------------------------------------------

   procedure Move
     (Source  : Wide_Wide_String;
      Target  : out Wide_Wide_String;
      Drop    : Truncation := Error;
      Justify : Alignment  := Left;
      Pad     : Wide_Wide_Character  := Ada.Strings.Wide_Wide_Space);

   ------------------------
   -- Search Subprograms --
   ------------------------

   function Index
     (Source  : Wide_Wide_String;
      Pattern : Wide_Wide_String;
      Going   : Direction := Forward;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping :=
                  Wide_Wide_Maps.Identity) return Natural
   with
     Global => null,
     Post   =>

       --  Pattern is in Source from this place on

       Index'Result = 0
         or else
           Index'Result
             in Source'First .. Source'Last - (Pattern'Length - 1);

   function Index
     (Source  : Wide_Wide_String;
      Pattern : Wide_Wide_String;
      Going   : Direction := Forward;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping_Function)
      return Natural
   with
     Post =>

       --  Pattern is in Source from this place on

       Index'Result = 0
         or else
           Index'Result
             in Source'First .. Source'Last - (Pattern'Length - 1);

   function Index
     (Source : Wide_Wide_String;
      Set    : Wide_Wide_Maps.Wide_Wide_Character_Set;
      Test   : Membership := Inside;
      Going  : Direction  := Forward) return Natural
   with
     Global => null,
     Post   =>
       Index'Result in 0 | Source'Range;

   function Index
     (Source  : Wide_Wide_String;
      Pattern : Wide_Wide_String;
      From    : Positive;
      Going   : Direction := Forward;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping :=
                  Wide_Wide_Maps.Identity)
      return Natural
   with
     Global => null,
     Post   =>

       --  Pattern is in Source from this place on, and it does not begin
       --  before From or, if Going = Backward, end after it.

       Index'Result = 0
         or else
           (Index'Result
              in Source'First .. Source'Last - (Pattern'Length - 1)
            and then
              (if Going = Forward
               then Index'Result >= From
               else Index'Result <= From - (Pattern'Length - 1)));
   pragma Ada_05 (Index);

   function Index
     (Source  : Wide_Wide_String;
      Pattern : Wide_Wide_String;
      From    : Positive;
      Going   : Direction := Forward;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping_Function)
      return Natural
   with
     Post =>

       --  Pattern is in Source from this place on, and it does not begin
       --  before From or, if Going = Backward, end after it.

       Index'Result = 0
         or else
           (Index'Result
              in Source'First .. Source'Last - (Pattern'Length - 1)
            and then
              (if Going = Forward
               then Index'Result >= From
               else Index'Result <= From - (Pattern'Length - 1)));
   pragma Ada_05 (Index);

   function Index
     (Source  : Wide_Wide_String;
      Set     : Wide_Wide_Maps.Wide_Wide_Character_Set;
      From    : Positive;
      Test    : Membership := Inside;
      Going   : Direction := Forward) return Natural
   with
     Global => null,
     Post   =>
       Index'Result = 0
         or else
           (Index'Result in Source'Range
            and then
              (if Going = Forward
               then Index'Result >= From
               else Index'Result <= From));
   pragma Ada_05 (Index);

   function Index_Non_Blank
     (Source : Wide_Wide_String;
      Going  : Direction := Forward) return Natural
   with
     Global => null,
     Post   =>
       (if Index_Non_Blank'Result = 0
        then (for all C of Source => C = Wide_Wide_Space)
        else
          Index_Non_Blank'Result in Source'Range
            and then Source (Index_Non_Blank'Result) /= Wide_Wide_Space
            and then
              (for all J in Source'Range =>
                 (if (if Going = Forward
                      then J < Index_Non_Blank'Result
                      else J > Index_Non_Blank'Result)
                  then Source (J) = Wide_Wide_Space)));

   function Index_Non_Blank
     (Source : Wide_Wide_String;
      From   : Positive;
      Going  : Direction := Forward) return Natural
   with
     Global => null,
     Post   =>
       (if Index_Non_Blank'Result = 0
        then
          (for all J in Source'Range =>
             (if (if Going = Forward then J >= From else J <= From)
              then Source (J) = Wide_Wide_Space))
        else
          Index_Non_Blank'Result in Source'Range
            and then Source (Index_Non_Blank'Result) /= Wide_Wide_Space
            and then
              (if Going = Forward
               then Index_Non_Blank'Result >= From
               else Index_Non_Blank'Result <= From)
            and then
              (for all J in Source'Range =>
                 (if (if Going = Forward
                      then J in From .. Index_Non_Blank'Result - 1
                      else J in Index_Non_Blank'Result + 1 .. From)
                  then Source (J) = Wide_Wide_Space)));
   pragma Ada_05 (Index_Non_Blank);

   function Count
     (Source  : Wide_Wide_String;
      Pattern : Wide_Wide_String;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping :=
                  Wide_Wide_Maps.Identity)
      return Natural
   with
     Global => null,
     Post   =>

       --  There is room for no more occurrences, as they do not overlap. The
       --  search does not work at the last index of all.

       (if Pattern'Length > 0 and then Source'Last < Natural'Last
        then Count'Result <= Source'Length / Pattern'Length);

   function Count
     (Source  : Wide_Wide_String;
      Pattern : Wide_Wide_String;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping_Function)
      return Natural
   with
     Post =>

       --  There is room for no more occurrences, as they do not overlap. The
       --  search does not work at the last index of all.

       (if Pattern'Length > 0 and then Source'Last < Natural'Last
        then Count'Result <= Source'Length / Pattern'Length);

   function Count
     (Source : Wide_Wide_String;
      Set    : Wide_Wide_Maps.Wide_Wide_Character_Set) return Natural
   with
     Global => null,
     Post   =>
       Count'Result <= Source'Length;

   procedure Find_Token
     (Source : Wide_Wide_String;
      Set    : Wide_Wide_Maps.Wide_Wide_Character_Set;
      From   : Positive;
      Test   : Membership;
      First  : out Positive;
      Last   : out Natural);
   pragma Ada_2012 (Find_Token);

   procedure Find_Token
     (Source : Wide_Wide_String;
      Set    : Wide_Wide_Maps.Wide_Wide_Character_Set;
      Test   : Membership;
      First  : out Positive;
      Last   : out Natural);

   ----------------------------------------------
   -- Wide_Wide_String Translation Subprograms --
   ----------------------------------------------

   function Translate
     (Source  : Wide_Wide_String;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping)
      return Wide_Wide_String
   with
     Global => null,
     Post   =>
       Translate'Result'First = 1
         and then Translate'Result'Last = Source'Length
         and then
           (for all J in Translate'Result'Range =>
              Translate'Result (J) =
                Wide_Wide_Maps.Value
                  (Mapping, Source (Source'First + (J - 1))));

   procedure Translate
     (Source  : in out Wide_Wide_String;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping);

   function Translate
     (Source  : Wide_Wide_String;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping_Function)
      return Wide_Wide_String
   with
     Post =>
       Translate'Result'First = 1
         and then Translate'Result'Last = Source'Length;

   procedure Translate
     (Source  : in out Wide_Wide_String;
      Mapping : Wide_Wide_Maps.Wide_Wide_Character_Mapping_Function);

   -------------------------------------------------
   -- Wide_Wide_String Transformation Subprograms --
   -------------------------------------------------

   function Replace_Slice
     (Source : Wide_Wide_String;
      Low    : Positive;
      High   : Natural;
      By     : Wide_Wide_String) return Wide_Wide_String
   with
     Global => null,
     Pre    =>

       --  Index_Error is raised if there is no index after Source

       Source'Last < Natural'Last
         and then Low - 1 <= Source'Last
         and then High >= Source'First - 1
         and then (if High >= Low
                   then Natural'Max (0, Low - Source'First)
                        <= Natural'Last
                           - By'Length
                           - Natural'Max (Source'Last - High, 0)
                   else Source'Length <= Natural'Last - By'Length),
     Post   =>
       Replace_Slice'Result'First = 1
         and then
           Replace_Slice'Result'Last =
             (if High >= Low
              then Integer'Max (Low - Source'First, 0) + By'Length
                     + Integer'Max (Source'Last - High, 0)
              else Source'Length + By'Length)
         and then
           (for all J in Replace_Slice'Result'Range =>
              Replace_Slice'Result (J) =
                (if J <= Low - Source'First
                 then Source (Source'First + (J - 1))
                 elsif J <= Integer'Max (0, Low - Source'First) + By'Length
                 then
                   By (By'First
                         + (J - 1 - Integer'Max (0, Low - Source'First)))
                 else Source (Source'Last - (Replace_Slice'Result'Last - J))));

   procedure Replace_Slice
     (Source  : in out Wide_Wide_String;
      Low     : Positive;
      High    : Natural;
      By      : Wide_Wide_String;
      Drop    : Truncation := Error;
      Justify : Alignment  := Left;
      Pad     : Wide_Wide_Character  := Ada.Strings.Wide_Wide_Space);

   function Insert
     (Source   : Wide_Wide_String;
      Before   : Positive;
      New_Item : Wide_Wide_String) return Wide_Wide_String
   with
     Global => null,
     Pre    =>

       --  Index_Error is raised if there is no index after Source

       Source'Last < Natural'Last
         and then Before - 1 in Source'First - 1 .. Source'Last
         and then Source'Length <= Natural'Last - New_Item'Length,
     Post   =>
       Insert'Result'First = 1
         and then
           Insert'Result'Last = Source'Length + New_Item'Length
         and then
           (for all J in Insert'Result'Range =>
              Insert'Result (J) =
                (if J <= Before - Source'First
                 then Source (Source'First + (J - 1))
                 elsif J - (Before - Source'First) <= New_Item'Length
                 then
                   New_Item
                     (New_Item'First + (J - 1 - (Before - Source'First)))
                 else Source (Source'Last - (Insert'Result'Last - J))));

   procedure Insert
     (Source   : in out Wide_Wide_String;
      Before   : Positive;
      New_Item : Wide_Wide_String;
      Drop     : Truncation := Error);

   function Overwrite
     (Source   : Wide_Wide_String;
      Position : Positive;
      New_Item : Wide_Wide_String) return Wide_Wide_String
   with
     Global => null,
     Pre    =>

       --  Index_Error is raised if there is no index after Source

       Source'Last < Natural'Last
         and then Position - 1 in Source'First - 1 .. Source'Last
         and then
           Position - Source'First <= Natural'Last - New_Item'Length,
     Post   =>
       Overwrite'Result'First = 1
         and then
           Overwrite'Result'Last =
             Integer'Max (Source'Length,
                          Position - Source'First + New_Item'Length)
         and then
           (for all J in Overwrite'Result'Range =>
              Overwrite'Result (J) =
                (if J - 1 - (Position - Source'First)
                      in 0 .. New_Item'Length - 1
                 then
                   New_Item
                     (New_Item'First + (J - 1 - (Position - Source'First)))
                 else Source (Source'First + (J - 1))));

   procedure Overwrite
     (Source   : in out Wide_Wide_String;
      Position : Positive;
      New_Item : Wide_Wide_String;
      Drop     : Truncation := Right);

   function Delete
     (Source  : Wide_Wide_String;
      From    : Positive;
      Through : Natural) return Wide_Wide_String
   with
     Global => null,
     Pre    => From in Source'Range and then Through <= Source'Last,
     Post   =>

       --  The lower bound is that of Source, not 1

       Delete'Result'First = Source'First
         and then
           Delete'Result'Last =
             (if From > Through
              then Source'Last
              else Source'Last - (Through - From + 1))
         and then
           (for all J in Delete'Result'Range =>
              Delete'Result (J) =
                (if J < From or else From > Through
                 then Source (J)
                 else Source (J + (Through - From + 1))));

   procedure Delete
     (Source  : in out Wide_Wide_String;
      From    : Positive;
      Through : Natural;
      Justify : Alignment := Left;
      Pad     : Wide_Wide_Character := Ada.Strings.Wide_Wide_Space);

   -------------------------------------------
   -- Wide_Wide_String Selector Subprograms --
   -------------------------------------------

   function Trim
     (Source : Wide_Wide_String;
      Side   : Trim_End) return Wide_Wide_String
   with
     Global => null,
     Post   =>

       --  The search for blanks does not work at the last index of all

       Trim'Result'First = 1
         and then
           (if Source'Last < Natural'Last
            then
              Trim'Result'Last in 0 .. Source'Length

                --  No blank is left at the ends

                and then
                  (if Trim'Result'Last > 0
                   then
                     (if Side /= Right then Trim'Result (1) /= Wide_Wide_Space)
                       and then
                         (if Side /= Left
                          then
                            Trim'Result (Trim'Result'Last)
                              /= Wide_Wide_Space)));

   procedure Trim
     (Source  : in out Wide_Wide_String;
      Side    : Trim_End;
      Justify : Alignment      := Left;
      Pad     : Wide_Wide_Character := Wide_Wide_Space);

   function Trim
     (Source : Wide_Wide_String;
      Left   : Wide_Wide_Maps.Wide_Wide_Character_Set;
      Right  : Wide_Wide_Maps.Wide_Wide_Character_Set)
      return Wide_Wide_String
   with
     Global => null,
     Post   =>

       --  The search for blanks does not work at the last index of all

       Trim'Result'First = 1
         and then
           (if Source'Last < Natural'Last
            then
              Trim'Result'Last in 0 .. Source'Length);

   procedure Trim
     (Source  : in out Wide_Wide_String;
      Left    : Wide_Wide_Maps.Wide_Wide_Character_Set;
      Right   : Wide_Wide_Maps.Wide_Wide_Character_Set;
      Justify : Alignment := Ada.Strings.Left;
      Pad     : Wide_Wide_Character := Ada.Strings.Wide_Wide_Space);

   function Head
     (Source : Wide_Wide_String;
      Count  : Natural;
      Pad    : Wide_Wide_Character := Ada.Strings.Wide_Wide_Space)
      return Wide_Wide_String
   with
     Global => null,
     Post   =>
       Head'Result'First = 1
         and then Head'Result'Last = Count
         and then
           (for all J in Head'Result'Range =>
              Head'Result (J) =
                (if J <= Source'Length
                 then Source (Source'First + (J - 1))
                 else Pad));

   procedure Head
     (Source  : in out Wide_Wide_String;
      Count   : Natural;
      Justify : Alignment := Left;
      Pad     : Wide_Wide_Character := Ada.Strings.Wide_Wide_Space);

   function Tail
     (Source : Wide_Wide_String;
      Count  : Natural;
      Pad    : Wide_Wide_Character := Ada.Strings.Wide_Wide_Space)
      return Wide_Wide_String
   with
     Global => null,
     Post   =>
       Tail'Result'First = 1
         and then Tail'Result'Last = Count
         and then
           (for all J in Tail'Result'Range =>
              Tail'Result (J) =
                (if Count - J < Source'Length
                 then Source (Source'Last - (Count - J))
                 else Pad));

   procedure Tail
     (Source  : in out Wide_Wide_String;
      Count   : Natural;
      Justify : Alignment := Left;
      Pad     : Wide_Wide_Character := Ada.Strings.Wide_Wide_Space);

   --------------------------------------------
   -- Wide_Wide_String Constructor Functions --
   --------------------------------------------

   function "*"
     (Left  : Natural;
      Right : Wide_Wide_Character) return Wide_Wide_String
   with
     Global => null,
     Post   =>
       "*"'Result'First = 1
         and then "*"'Result'Last = Left
         and then (for all C of "*"'Result => C = Right);

   function "*"
     (Left  : Natural;
      Right : Wide_Wide_String) return Wide_Wide_String
   with
     Global => null,
     Pre    => (if Right'Length /= 0 then Left <= Natural'Last / Right'Length),
     Post   =>
       "*"'Result'First = 1
         and then "*"'Result'Last = Left * Right'Length
         and then
           (for all J in "*"'Result'Range =>
              "*"'Result (J) =
                Right (Right'First + (J - 1) mod Right'Length));

end Ada.Strings.Wide_Wide_Fixed;
