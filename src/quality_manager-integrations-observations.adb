with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.SHA256;

package body Quality_Manager.Integrations.Observations is
   use type Interfaces.Unsigned_64;
   Marker : constant String := "audit-peak-kib=";

   function Measurement (Data : String) return Observation is
      Start : constant Natural := Ada.Strings.Fixed.Index (Data, Marker);
      Last : constant Integer := (if Data'Length > 0 and then Data (Data'Last) = ASCII.LF
                                  then Data'Last - 1 else Data'Last);
      First : constant Positive := Start + Marker'Length;
      Bad : constant Observation := (Invalid_Measurement, 0);
   begin
      if Start = 0 then return (Missing_Measurement, 0); end if;
      if (Start /= Data'First and then Data (Start - 1) /= ASCII.LF)
        or else Last - First not in 0 .. 12
        or else (for some C of Data (First .. Last) => C not in '0' .. '9')
      then return Bad; end if;
      declare
         Peak : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Value (Data (First .. Last));
      begin
         return (if Peak in 1 .. 2 ** 40 - 1 then (Completed, Peak) else Bad);
      end;
   end Measurement;

   function Inspect (Value : Processes.Execution_Result; Require_Peak : Boolean) return Observation is
   begin
      if Value.Cancelled then return (Cancelled, 0);
      elsif Value.Timed_Out then return (Timed_Out, 0);
      elsif Value.Output_Exceeded then return (Output_Limit, 0);
      elsif not Value.Started then return (Launch_Failed, 0);
      elsif Value.Exit_Status = 1 and then Length (Value.Standard_Output) = 0
        and then Value.Error_Output = "Another Phase 12 run is active" & ASCII.LF
      then return (Workspace_Busy, 0);
      elsif Value.Exit_Status /= 0 then return (Command_Failed, 0);
      elsif Require_Peak then return Measurement (To_String (Value.Error_Output));
      else return (Completed, 0);
      end if;
   end Inspect;

   function Diagnostic (Value : Processes.Execution_Result; Result : Observation) return String is
     (Result.Kind'Image & " exit=" & Value.Exit_Status'Image & " stderr_sha256="
      & GNAT.SHA256.Digest (To_String (Value.Error_Output)));
end Quality_Manager.Integrations.Observations;
