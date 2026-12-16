with Ada.Strings.Unbounded;
with Quality_Manager.Results;

--  Loads and validates coordinator configuration.
package Quality_Manager.Config is
   --  Loads legacy settings and validates complete production contracts without granting operational authority.

   type Project_Mode is (Disabled, Observe, Supervised, Autonomous);
   --  Project policy can restrict this ordered global authority ceiling.
   --  @enum Disabled No scheduled work.
   --  @enum Observe Assessment and planning only.
   --  @enum Supervised Separately authorized execution and manual integration.
   --  @enum Autonomous Execution and integration still require independent policy authorization.

   type Notification_Transport is (Local, External);
   --  Configuration selects transport; it never grants sending authority.
   --  @enum Local Durable local inbox only.
   --  @enum External Transport requires its separately verified authority reference.

   type Production_Options is record
      Validated : Boolean := False;
      Deployment_Identity : Ada.Strings.Unbounded.Unbounded_String;
      Root : Ada.Strings.Unbounded.Unbounded_String;
      State_Directory : Ada.Strings.Unbounded.Unbounded_String;
      Global_Mode : Project_Mode := Observe;
      Onboarding_Mode : Project_Mode := Observe;
      Backup_Directory : Ada.Strings.Unbounded.Unbounded_String;
      Restore_Staging : Ada.Strings.Unbounded.Unbounded_String;
      Backup_Interval_Seconds : Positive := 3_600;
      Retained_Recovery_Points : Positive := 2;
      Transport : Notification_Transport := Local;
      Transport_Authority_Reference : Ada.Strings.Unbounded.Unbounded_String;
      Resource_Admission_Enabled : Boolean := True;
      Minimum_Memory_MiB : Positive := 4_096;
      Minimum_Disk_MiB : Positive := 10_240;
      Maximum_CPU_Percent : Positive := 85;
      Resource_Sampling_Seconds : Positive := 10;
      Assessment_Memory_MiB : Positive := 2_048;
      Proof_Memory_MiB : Positive := 4_096;
      Agent_Memory_MiB : Positive := 16_384;
      Prefer_Interactive : Boolean := True;
      Health_Sampling_Seconds : Positive := 10;
      Unresponsive_Seconds : Positive := 60;
   end record;
   --  Validated deployment settings; reading them performs no operational mutation.
   --  @field Validated True only after the complete v1 contract passes; never an activation grant.
   --  @field Deployment_Identity Stable local deployment identity.
   --  @field Root Absolute normalized installation root.
   --  @field State_Directory Normalized coordinator state directory.
   --  @field Global_Mode Configured ceiling; independent authorization remains required.
   --  @field Onboarding_Mode Default project mode, bounded by the global ceiling.
   --  @field Backup_Directory Destination for coordinated backup publication.
   --  @field Restore_Staging Isolated restoration staging path.
   --  @field Backup_Interval_Seconds Bounded requested backup interval.
   --  @field Retained_Recovery_Points At least one validated recovery point must remain.
   --  @field Transport Requested notification transport.
   --  @field Transport_Authority_Reference Reference to separately verified external transport authority.
   --  @field Resource_Admission_Enabled Admission remains mandatory in the production contract.
   --  @field Minimum_Memory_MiB Configured minimum available host memory; not a capacity measurement.
   --  @field Minimum_Disk_MiB Configured minimum available disk space.
   --  @field Maximum_CPU_Percent Configured CPU utilization ceiling.
   --  @field Resource_Sampling_Seconds Requested resource sampling interval.
   --  @field Assessment_Memory_MiB Conservative assessment estimate.
   --  @field Proof_Memory_MiB Conservative proof estimate.
   --  @field Agent_Memory_MiB Mandatory configured model estimate; authoritative planning remains upstream.
   --  @field Prefer_Interactive Preserve interactive responsiveness.
   --  @field Health_Sampling_Seconds Independent health sampling interval.
   --  @field Unresponsive_Seconds Health timeout must exceed the sampling interval.

   --  Public contract for this Quality Manager unit.
   type Settings is record
      Coordinator_Database  : Ada.Strings.Unbounded.Unbounded_String;
      Quality_Database      : Ada.Strings.Unbounded.Unbounded_String;
      Quality_Policy        : Ada.Strings.Unbounded.Unbounded_String;
      Ada_Quality_Executable : Ada.Strings.Unbounded.Unbounded_String;
      Ada_Quality_Summary_Executable : Ada.Strings.Unbounded.Unbounded_String;
      Improve_Executable    : Ada.Strings.Unbounded.Unbounded_String;
      Improve_Config        : Ada.Strings.Unbounded.Unbounded_String;
      Improve_State         : Ada.Strings.Unbounded.Unbounded_String;
      Model_Runner_Executable : Ada.Strings.Unbounded.Unbounded_String;
      Model_Runner_Evidence_Executable : Ada.Strings.Unbounded.Unbounded_String;
      Assessment_Workers    : Positive := 4;
      Agent_Workers         : Positive := 1;
      Maximum_Task_Seconds  : Positive := 3_600;
      Remediation_Attempts  : Positive := 2;
      Dry_Run               : Boolean := True;
      Production            : Production_Options;
   end record;
   --  Settings record.
   --  @field Coordinator_Database Coordinator Database.
   --  @field Quality_Database Quality Database.
   --  @field Quality_Policy Quality Policy.
   --  @field Ada_Quality_Executable Ada Quality Executable.
   --  @field Ada_Quality_Summary_Executable Ada Quality Summary Executable.
   --  @field Improve_Executable Improve Executable.
   --  @field Improve_Config Improve Config.
   --  @field Improve_State Improve State.
   --  @field Model_Runner_Executable Model Runner Executable.
   --  @field Model_Runner_Evidence_Executable Explicit read-only native SDK evidence adapter; empty disables capture.
   --  @field Assessment_Workers Assessment Workers.
   --  @field Agent_Workers Agent Workers.
   --  @field Maximum_Task_Seconds Maximum Task Seconds.
   --  @field Remediation_Attempts Remediation Attempts.
   --  @field Dry_Run Dry Run.
   --  @field Production Complete versioned production options, unvalidated for legacy TOML.

   function Defaults return Settings;
   --  Return Defaults.
   --  @return Defaults result.

   procedure Load
     (Path     : String;
      Required : Boolean;
      Item     : out Settings;
      Result   : out Quality_Manager.Results.Operation_Result);
   --  Perform Load.
   --  @param Path Path.
   --  @param Required Required.
   --  @param Item Item.
   --  @param Result Result.

   procedure Load_Production
     (Path : String; Expected_Identity : String; Item : out Settings;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Load a complete production contract bound to the operator-selected deployment identity.
   --  @param Path Required versioned JSON configuration path.
   --  @param Expected_Identity Exact nonempty deployment identity expected by the caller.
   --  @param Item Validated settings, or conservative defaults on any refusal.
   --  @param Result Normalized validation and identity-binding result.

   function Normalize_Path (Path : String) return String;
   --  Return Normalize Path.
   --  @param Path Path.
   --  @return Normalize Path result.
   function Is_Valid_UTF_8 (Text : String) return Boolean;
   --  Return Is Valid UTF 8.
   --  @param Text Text.
   --  @return Is Valid UTF 8 result.
end Quality_Manager.Config;
