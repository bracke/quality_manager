with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;

package body Quality_Manager.Config.Production is
   package D renames Jsonlib.Documents;
   use type D.Value_Kind;
   use Quality_Manager.Results;
   Invalid_Config : exception;

   procedure Require (Condition : Boolean; Field : String) is
   begin
      if not Condition then raise Invalid_Config with Field; end if;
   end Require;

   procedure Parse (Text : String; Item : out Settings; Result : out Operation_Result) is
      Doc : D.Document;
      Error : Jsonlib.Errors.Error_Info;
      Candidate : Settings := Defaults;
      Options : Production_Options;
      Root, Deployment, Onboarding, Runtime, Maintenance, Backup, Notifications, Resources, Health : D.Node;

      procedure Object_Keys (Node : D.Node; Allowed : String) is
      begin
         Require (Doc.Kind (Node) = D.Object_Value, "object required");
         for Index in 1 .. Doc.Length (Node) loop
            Require (Ada.Strings.Fixed.Index (Allowed, "|" & Doc.Name (Node, Index) & "|") > 0,
                     "unknown field: " & Doc.Name (Node, Index));
         end loop;
      end Object_Keys;

      function Value (Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
         Found : D.Node;
      begin
         Require (Doc.Has_Member (Node, Key), "missing field: " & Key);
         Found := Doc.Member (Node, Key);
         Require (Doc.Kind (Found) = Kind, "missing or mistyped field: " & Key);
         return Found;
      end Value;

      function String_Value (Node : D.Node; Key : String; Empty : Boolean := False) return String is
         Found : constant String := Doc.As_String (Value (Node, Key, D.String_Value));
      begin
         Require ((Empty or else Found'Length > 0) and then Found'Length <= 4_096,
                  "empty or excessive string: " & Key);
         Require ((for all C of Found => C >= ' ' and then C /= ASCII.DEL),
                  "control character in field: " & Key);
         return Found;
      end String_Value;

      function Number (Node : D.Node; Key : String; Maximum : Positive) return Positive is
         Found : constant Long_Long_Integer := Doc.As_Integer (Value (Node, Key, D.Integer_Value));
      begin
         Require (Found in 1 .. Long_Long_Integer (Maximum), "out of range: " & Key);
         return Positive (Found);
      end Number;

      function Flag (Node : D.Node; Key : String) return Boolean is
        (Doc.As_Boolean (Value (Node, Key, D.Boolean_Value)));

      function Mode (Key : String) return Project_Mode is
         Found : constant String := String_Value (Onboarding, Key);
      begin
         if Found = "disabled" then return Disabled;
         elsif Found = "observe" then return Observe;
         elsif Found = "supervised" then return Supervised;
         elsif Found = "autonomous" then return Autonomous;
         else raise Invalid_Config with "unsupported mode: " & Key;
         end if;
      end Mode;

      function Path (Node : D.Node; Key : String) return Unbounded_String is
         Found : constant String := String_Value (Node, Key);
      begin
         return To_Unbounded_String
           (Normalize_Path ((if Found (Found'First) = '/' then "" else To_String (Options.Root) & "/") & Found));
      end Path;

      procedure Read_Deployment is
         Identity : constant String := String_Value (Deployment, "identity");
         Base : constant String := String_Value (Deployment, "root");
      begin
         Object_Keys (Deployment, "|identity|root|state|");
         Require (Identity'Length <= 128
                  and then (for all C of Identity => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '_' | '.'),
                  "invalid deployment identity");
         Require (Base (Base'First) = '/', "deployment root must be absolute");
         Options.Deployment_Identity := To_Unbounded_String (Identity);
         Options.Root := To_Unbounded_String (Normalize_Path (Base));
         Require (Options.Root /= "/", "deployment root cannot be the filesystem root");
         Options.State_Directory := Path (Deployment, "state");
         Object_Keys (Onboarding, "|global_mode|default_mode|");
         Options.Global_Mode := Mode ("global_mode");
         if Doc.Has_Member (Onboarding, "default_mode") then Options.Onboarding_Mode := Mode ("default_mode"); end if;
         Require (Options.Onboarding_Mode <= Options.Global_Mode, "onboarding cannot enlarge global authority");
      end Read_Deployment;

      procedure Read_Runtime is
      begin
         Object_Keys
           (Runtime, "|coordinator_database|quality_database|quality_policy|ada_quality|ada_quality_summary|"
            & "improve|improve_config|improve_state|model_runner|model_runner_evidence|");
         Candidate.Coordinator_Database := Path (Runtime, "coordinator_database");
         Candidate.Quality_Database := Path (Runtime, "quality_database");
         Candidate.Quality_Policy := Path (Runtime, "quality_policy");
         Candidate.Ada_Quality_Executable := Path (Runtime, "ada_quality");
         Candidate.Ada_Quality_Summary_Executable := Path (Runtime, "ada_quality_summary");
         Candidate.Improve_Executable := Path (Runtime, "improve");
         Candidate.Improve_Config := Path (Runtime, "improve_config");
         Candidate.Improve_State := Path (Runtime, "improve_state");
         Candidate.Model_Runner_Executable := Path (Runtime, "model_runner");
         Candidate.Model_Runner_Evidence_Executable := Path (Runtime, "model_runner_evidence");
         Require (Candidate.Coordinator_Database /= Candidate.Quality_Database
                  and then Candidate.Coordinator_Database /= Candidate.Improve_State
                  and then Candidate.Quality_Database /= Candidate.Improve_State,
                  "authoritative databases must have distinct paths");
      end Read_Runtime;

      procedure Read_Maintenance is
      begin
         Object_Keys (Maintenance, "|assessment_workers|agent_workers|maximum_task_seconds|remediation_attempts|");
         Candidate.Assessment_Workers := Number (Maintenance, "assessment_workers", 64);
         Candidate.Agent_Workers := Number (Maintenance, "agent_workers", 64);
         Candidate.Maximum_Task_Seconds := Number (Maintenance, "maximum_task_seconds", 86_400);
         Candidate.Remediation_Attempts := Number (Maintenance, "remediation_attempts", 10);
      end Read_Maintenance;

      procedure Read_Backup is
      begin
         Object_Keys (Backup, "|directory|staging|interval_seconds|retained_points|");
         Options.Backup_Directory := Path (Backup, "directory");
         Options.Restore_Staging := Path (Backup, "staging");
         Require (Options.Backup_Directory /= Options.Restore_Staging
                  and then Options.Backup_Directory /= Options.State_Directory
                  and then Options.Restore_Staging /= Options.State_Directory
                  and then Options.Backup_Directory /= Options.Root and then Options.Restore_Staging /= Options.Root
                  and then Options.State_Directory /= Options.Root,
                  "backup, state, root and restoration staging must be distinct");
         Options.Backup_Interval_Seconds := Number (Backup, "interval_seconds", 604_800);
         Options.Retained_Recovery_Points := Number (Backup, "retained_points", 10_000);
      end Read_Backup;

      procedure Read_Notifications is
         Transport : constant String := String_Value (Notifications, "transport");
      begin
         Object_Keys (Notifications, "|transport|authority_reference|");
         Options.Transport_Authority_Reference := To_Unbounded_String
           (String_Value (Notifications, "authority_reference", Empty => True));
         if Transport = "local" then Options.Transport := Local;
         elsif Transport = "external" then
            Options.Transport := External;
            Require (Length (Options.Transport_Authority_Reference) > 0,
                     "external transport needs authority reference");
         else raise Invalid_Config with "unsupported notification transport";
         end if;
      end Read_Notifications;

      procedure Read_Resources is
      begin
         Object_Keys
           (Resources, "|enabled|minimum_memory_mib|minimum_disk_mib|maximum_cpu_percent|sampling_seconds|"
            & "unknown_capacity|assessment_memory_mib|proof_memory_mib|agent_memory_mib|prefer_interactive|");
         Options.Resource_Admission_Enabled := Flag (Resources, "enabled");
         Require (Options.Resource_Admission_Enabled, "production resource admission must remain enabled");
         Require (String_Value (Resources, "unknown_capacity") = "defer", "unknown capacity must defer");
         Options.Minimum_Memory_MiB := Number (Resources, "minimum_memory_mib", 1_048_576);
         Options.Minimum_Disk_MiB := Number (Resources, "minimum_disk_mib", 1_000_000_000);
         Options.Maximum_CPU_Percent := Number (Resources, "maximum_cpu_percent", 100);
         Options.Resource_Sampling_Seconds := Number (Resources, "sampling_seconds", 3_600);
         Options.Assessment_Memory_MiB := Number (Resources, "assessment_memory_mib", 1_048_576);
         Options.Proof_Memory_MiB := Number (Resources, "proof_memory_mib", 1_048_576);
         Options.Agent_Memory_MiB := Number (Resources, "agent_memory_mib", 1_048_576);
         Options.Prefer_Interactive := Flag (Resources, "prefer_interactive");
      end Read_Resources;

      procedure Read_Health is
      begin
         Object_Keys (Health, "|sampling_seconds|unresponsive_seconds|");
         Options.Health_Sampling_Seconds := Number (Health, "sampling_seconds", 3_600);
         Options.Unresponsive_Seconds := Number (Health, "unresponsive_seconds", 86_400);
         Require (Options.Unresponsive_Seconds > Options.Health_Sampling_Seconds,
                  "health timeout must exceed its sampling interval");
      end Read_Health;
   begin
      Item := Defaults;
      Jsonlib.Parsers.Parse
        (Text, Doc, Error, (Max_Depth => 8, Max_Length => 65_536, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      if Jsonlib.Errors.Failed (Error) then
         Result := Make_Result (Invalid_Request, "production configuration requires bounded strict JSON",
                                "qm.config.production.syntax");
         return;
      end if;
      Root := Doc.Root;
      Object_Keys (Root, "|schema_version|kind|deployment|onboarding|runtime|maintenance|backup|notifications|"
                   & "resources|health|");
      if Number (Root, "schema_version", Positive'Last) /= 1
        or else String_Value (Root, "kind") /= "phase12-production-config"
      then
         Result := Make_Result (Incompatible_Contract, "unsupported production configuration contract",
                                "qm.config.production.contract");
         return;
      end if;
      Deployment := Value (Root, "deployment", D.Object_Value);
      Onboarding := Value (Root, "onboarding", D.Object_Value);
      Runtime := Value (Root, "runtime", D.Object_Value);
      Maintenance := Value (Root, "maintenance", D.Object_Value);
      Backup := Value (Root, "backup", D.Object_Value);
      Notifications := Value (Root, "notifications", D.Object_Value);
      Resources := Value (Root, "resources", D.Object_Value);
      Health := Value (Root, "health", D.Object_Value);
      Read_Deployment;
      Read_Runtime;
      Read_Maintenance;
      Read_Backup;
      Read_Notifications;
      Read_Resources;
      Read_Health;
      Options.Validated := True;
      Candidate.Production := Options;
      Item := Candidate;
      Result := Make_Result (Success);
   exception
      when E : Invalid_Config =>
         Result := Make_Result (Invalid_Request, Ada.Exceptions.Exception_Message (E), "qm.config.production.field");
   end Parse;
end Quality_Manager.Config.Production;
