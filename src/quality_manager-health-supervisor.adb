with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.SHA256;
with Hostkit.Host;
with Hostkit.Process;
with Quality_Manager.Frames;

package body Quality_Manager.Health.Supervisor is
   use Results;
   use type Seconds;
   package P renames Hostkit.Process;
   function Inspect
     (Policy : Config.Production_Options; Expected_Store : String;
      Expected : Registration; Heartbeat : Pulse) return Observation
   is
      Now : constant Seconds := Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
      Actual : Text;

      function Observed (Why : Finding) return Observation is
         Data : Text;
      begin
         Frames.Put (Data, "coordinator-probe-v1");
         Frames.Put (Data, To_String (Expected.Deployment));
         Frames.Put (Data, Expected_Store);
         Frames.Put (Data, Expected.PID'Image);
         Frames.Put (Data, To_String (Expected.Instance));
         Frames.Put (Data, To_String (Actual));
         Frames.Put (Data, Heartbeat.At_Time'Image);
         Frames.Put (Data, Policy.Unresponsive_Seconds'Image);
         Frames.Put (Data, Now'Image);
         Frames.Put (Data, Why'Image);
         return (Why, ((if Why = Responsive then Available elsif Why = Unverified then Unknown else Failed),
                       Now, To_Unbounded_String (GNAT.SHA256.Digest (To_String (Data)))), Make_Result (Success));
      end Observed;
   begin
      if Expected.Version /= 1 or else Heartbeat.Source.Version /= 1 then
         return (Result => Make_Result (Incompatible_Contract, "unsupported supervisor version"), others => <>);
      elsif not Policy.Validated or else Policy.Unresponsive_Seconds <= Policy.Health_Sampling_Seconds
        or else Policy.Unresponsive_Seconds > 86_400 or else Policy.Health_Sampling_Seconds > 3_600
        or else Expected.PID = 0 or else Expected.PID = Hostkit.Host.Own_Process_Id
        or else Length (Expected.Instance) not in 1 .. 256 or else Heartbeat.At_Time > Now
      then
         return (Result => Make_Result (Invalid_Request, "invalid independent supervisor probe"), others => <>);
      elsif Expected_Store = "" or else Expected.Store_Id /= Expected_Store or else Heartbeat.Source /= Expected
        or else Expected.Deployment /= Policy.Deployment_Identity or else Length (Expected.Deployment) = 0
      then
         return (Result => Make_Result (Integrity_Error, "coordinator identity mismatch"), others => <>);
      end if;
      case P.Presence_Of (Expected.PID) is
         when P.Absent => return Observed (Gone);
         when P.Unknown => return Observed (Unverified);
         when P.Present => Actual := To_Unbounded_String (P.Identity_Of (Expected.PID));
      end case;
      if Length (Actual) = 0 then return Observed (Unverified);
      elsif Actual /= Expected.Instance then return Observed (Replaced);
      elsif Heartbeat.At_Time = 0 or else Now - Heartbeat.At_Time >= Seconds (Policy.Unresponsive_Seconds) then
         return Observed (Stalled);
      end if;
      return Observed (Responsive);
   end Inspect;
end Quality_Manager.Health.Supervisor;
