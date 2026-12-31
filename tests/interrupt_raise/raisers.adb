with Ada.Exceptions;

package body Raisers is

   protected body Object is

      procedure Handles
        (Event : in out Ada.Real_Time.Timing_Events.Timing_Event)
      is
         pragma Unreferenced (Event);
         Result : Integer;
      begin
         Result := 1 / Zero;
         Has_Gone_On := Result = 0 or else Result /= 0;
      exception
         when E : Constraint_Error =>
            Was_Handled := Ada.Exceptions.Exception_Message (E)'Length > 0;
      end Handles;

      procedure Propagates
        (Event : in out Ada.Real_Time.Timing_Events.Timing_Event)
      is
         pragma Unreferenced (Event);
         Result : Integer;
      begin
         Was_Entered := True;
         Result := 1 / Zero;
         Has_Gone_On := Result = 0 or else Result /= 0;
      end Propagates;

      procedure Opens
        (Event : in out Ada.Real_Time.Timing_Events.Timing_Event)
      is
         pragma Unreferenced (Event);
      begin
         Is_Open := True;
      end Opens;

      entry Fails when Is_Open is
      begin
         Is_Open := False;
         raise Lost with "from the entry";
      end Fails;

      function Handled return Boolean is (Was_Handled);
      function Entered return Boolean is (Was_Entered);
      function Went_On return Boolean is (Has_Gone_On);

   end Object;

end Raisers;
