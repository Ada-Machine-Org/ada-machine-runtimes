with Measure;
with System;

procedure Timing_Test with Priority => System.Priority'First + 1 is
begin
   Measure.Run;
end Timing_Test;
