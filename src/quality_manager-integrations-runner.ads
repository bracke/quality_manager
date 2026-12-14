with Ada.Strings.Unbounded;
with Quality_Manager.Integrations.JSON_CLI;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Results;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Recovery_Contracts;

--  Adapts durable headless model_runner work operations.
package Quality_Manager.Integrations.Runner is
   --  Public contract for this Quality Manager unit.
   type Adapter is private;
   --  Adapter domain value.

   type Execution_State is
     (Not_Ready_State,
      Ready_State,
      Executing_State,
      Blocked_State,
      Awaiting_Integration_State,
      Verifying_State,
      Completed_State,
      Failed_State,
      Cancelled_State);
   --  Execution State values.
   --  @enum Not_Ready_State Not Ready State.
   --  @enum Ready_State Ready State.
   --  @enum Executing_State Executing State.
   --  @enum Blocked_State Blocked State.
   --  @enum Awaiting_Integration_State Awaiting Integration State.
   --  @enum Verifying_State Verifying State.
   --  @enum Completed_State Completed State.
   --  @enum Failed_State Failed State.
   --  @enum Cancelled_State Cancelled State.

   type Execution_Request is record
      Project_Path                : Ada.Strings.Unbounded.Unbounded_String;
      Task_Id                     : Ada.Strings.Unbounded.Unbounded_String;
      Operation_Id                : Ada.Strings.Unbounded.Unbounded_String;
      Expected_Task_Revision      : Ada.Strings.Unbounded.Unbounded_String;
      Expected_Project_Identity   : Ada.Strings.Unbounded.Unbounded_String;
      Expected_Source_Fingerprint : Ada.Strings.Unbounded.Unbounded_String;
      Execution_Policy            : Ada.Strings.Unbounded.Unbounded_String;
      Timeout_Seconds              : Positive := 3_600;
   end record;
   --  Execution Request record.
   --  @field Project_Path Project Path.
   --  @field Task_Id Task Id.
   --  @field Operation_Id Operation Id.
   --  @field Expected_Task_Revision Expected Task Revision.
   --  @field Expected_Project_Identity Expected Project Identity.
   --  @field Expected_Source_Fingerprint Expected Source Fingerprint.
   --  @field Execution_Policy Execution Policy.
   --  @field Timeout_Seconds Timeout Seconds.

   type Task_Snapshot is record
      Operation_Id              : Ada.Strings.Unbounded.Unbounded_String;
      Project_Identity          : Ada.Strings.Unbounded.Unbounded_String;
      Source_Fingerprint        : Ada.Strings.Unbounded.Unbounded_String;
      Task_Id                   : Ada.Strings.Unbounded.Unbounded_String;
      Task_Revision             : Ada.Strings.Unbounded.Unbounded_String;
      Effective_Task_Revision   : Ada.Strings.Unbounded.Unbounded_String;
      Execution_Policy          : Ada.Strings.Unbounded.Unbounded_String;
      Execution_Generation      : Ada.Strings.Unbounded.Unbounded_String;
      State                     : Execution_State := Not_Ready_State;
      Native_Task_State         : Ada.Strings.Unbounded.Unbounded_String;
      Core_State                : Ada.Strings.Unbounded.Unbounded_String;
      Ready                     : Boolean := False;
      Workspace_Id              : Ada.Strings.Unbounded.Unbounded_String;
      Workspace_State           : Ada.Strings.Unbounded.Unbounded_String;
      Native_Result             : Ada.Strings.Unbounded.Unbounded_String;
      Audit_Reference           : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   --  Task Snapshot record.
   --  @field Operation_Id Operation Id.
   --  @field Project_Identity Project Identity.
   --  @field Source_Fingerprint Source Fingerprint.
   --  @field Task_Id Task Id.
   --  @field Task_Revision Task Revision.
   --  @field Effective_Task_Revision Effective Task Revision.
   --  @field Execution_Policy Execution Policy.
   --  @field Execution_Generation Execution Generation.
   --  @field State State.
   --  @field Native_Task_State Native Task State.
   --  @field Core_State Core State.
   --  @field Ready Ready.
   --  @field Workspace_Id Workspace Id.
   --  @field Workspace_State Workspace State.
   --  @field Native_Result Native Result.
   --  @field Audit_Reference Audit Reference.

   procedure Initialize
     (Item              : out Adapter;
      Executable        : String;
      Working_Directory : String := "";
      Evidence_Executable : String := "");
   --  Perform Initialize.
   --  @param Item Item.
   --  @param Executable Executable.
   --  @param Working_Directory Working Directory.
   --  @param Evidence_Executable Explicit qualified read-only SDK evidence adapter; empty disables evidence capture.

   procedure Initialize
     (Item : out Adapter; Executable : String; Working_Directory : String := "";
      Evidence_Executable : String := ""; Candidate_Evidence_Executable : String);
   --  Configure the additional owner adapter while preserving the original initializer profile.
   --  @param Item Adapter whose complete configuration is initialized.
   --  @param Executable Native headless work executable.
   --  @param Working_Directory Explicit child working directory.
   --  @param Evidence_Executable Recovery-only SDK evidence executable; empty disables recovery inspection.
   --  @param Candidate_Evidence_Executable Trusted candidate-check SDK adapter; empty disables candidate inspection.

   procedure Capabilities
     (Item   : Adapter;
      Result : out Quality_Manager.Integrations.JSON_CLI.Response);
   --  Perform Capabilities.
   --  @param Item Item.
   --  @param Result Result.

   procedure Inspect
     (Item         : Adapter;
      Project_Path : String;
      Task_Id      : String;
      Result       : out Quality_Manager.Integrations.JSON_CLI.Response);
   --  Perform Inspect.
   --  @param Item Item.
   --  @param Project_Path Project Path.
   --  @param Task_Id Task Id.
   --  @param Result Result.

   procedure Execute
     (Item    : Adapter;
      Request : Execution_Request;
      Result  : out Quality_Manager.Integrations.JSON_CLI.Response);
   --  Perform Execute.
   --  @param Item Item.
   --  @param Request Request.
   --  @param Result Result.

   procedure Status
     (Item         : Adapter;
      Project_Path : String;
      Operation_Id : String;
      Result       : out Quality_Manager.Integrations.JSON_CLI.Response);
   --  Perform Status.
   --  @param Item Item.
   --  @param Project_Path Project Path.
   --  @param Operation_Id Operation Id.
   --  @param Result Result.

   procedure Cancel
     (Item         : Adapter;
      Project_Path : String;
      Operation_Id : String;
      Result       : out Quality_Manager.Integrations.JSON_CLI.Response);
   --  Perform Cancel.
   --  @param Item Item.
   --  @param Project_Path Project Path.
   --  @param Operation_Id Operation Id.
   --  @param Result Result.

   procedure Recover
     (Item         : Adapter;
      Project_Path : String;
      Result       : out Quality_Manager.Integrations.JSON_CLI.Response);
   --  Perform Recover.
   --  @param Item Item.
   --  @param Project_Path Project Path.
   --  @param Result Result.

   procedure Integrate
     (Item         : Adapter;
      Project_Path : String;
      Operation_Id : String;
      Result       : out Quality_Manager.Integrations.JSON_CLI.Response);
   --  Perform Integrate.
   --  @param Item Item.
   --  @param Project_Path Project Path.
   --  @param Operation_Id Operation Id.
   --  @param Result Result.

   procedure Validate_Capabilities
     (Response : Quality_Manager.Integrations.JSON_CLI.Response;
      Result   : out Quality_Manager.Results.Operation_Result);
   --  Perform Validate Capabilities.
   --  @param Response Response.
   --  @param Result Result.

   type Verification_State is (Unavailable_Verification, Succeeded_Verification, Failed_Verification);
   --  Independent post-integration verification, distinct from successful source application.
   --  @enum Unavailable_Verification Integration has no usable registered-source verification receipt.
   --  @enum Succeeded_Verification Native verification explicitly passed with exact evidence.
   --  @enum Failed_Verification Native verification explicitly failed; recovery is required.
   type Qualified_Outcome is record
      Snapshot : Task_Snapshot;
      Verification : Verification_State := Unavailable_Verification;
      Verification_Id : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   --  Exact validated native application result; never infer verification success from integration alone.
   --  @field Snapshot Native operation evidence bound to every retained execution member.
   --  @field Verification Explicit independent native verification state.
   --  @field Verification_Id Native verification receipt, mandatory on succeeded verification.
   procedure Validate_Qualified_Capabilities
     (Response : Quality_Manager.Integrations.JSON_CLI.Response;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Require the exact source-bound qualified-integration-v2 capability and explicit integrate-qualified command.
   --  @param Response Native capabilities response.
   --  @param Result Unsupported or missing qualified contracts are compatibility failures.
   procedure Integrate_Qualified
     (Item : Adapter; Expected : Quality_Manager.Integration_Contracts.Binding;
      Response : out Quality_Manager.Integrations.JSON_CLI.Response; Timeout_Seconds : Positive := 3_600);
   --  Invoke only native integrate-qualified with exact retained claim bytes in a private temporary directory.
   --  @param Item Existing direct-argv native adapter.
   --  @param Expected Complete independently retained native binding; never a model-generated permission.
   --  @param Response Bounded native result; callers decode and journal it independently.
   --  @param Timeout_Seconds Finite integration and verification deadline.
   procedure Decode_Qualified_Outcome
     (Response : Quality_Manager.Integrations.JSON_CLI.Response;
      Expected : Quality_Manager.Integration_Contracts.Binding;
      Value : out Qualified_Outcome; Result : out Quality_Manager.Results.Operation_Result);
   --  Reject substituted claim, native provenance and unknown or inconsistent verification states.
   --  @param Response Native qualified-integration-outcome-v1 envelope.
   --  @param Expected Exact retained qualified request.
   --  @param Value Complete validated result on success, empty on failure.
   --  @param Result Integration may succeed with verification unavailable; this never certifies remediation success.

   type Recovery_Evidence is record
      Preimage_SHA256, Configuration, Issuer, Verifier_SHA256 : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   --  Current read-only native evidence, matched against the complete independently retained original request.
   --  @field Preimage_SHA256 Native SDK-validated original-file descriptor identity.
   --  @field Configuration Complete current native configuration fingerprint.
   --  @field Issuer Current operator-pinned independent authority identity.
   --  @field Verifier_SHA256 Current native verifier executable content digest.
   procedure Read_Recovery_Evidence
     (Item : Adapter; Original : Quality_Manager.Integration_Contracts.Binding;
      Value : out Recovery_Evidence; Result : out Quality_Manager.Results.Operation_Result);
   --  Capture through the explicitly configured SDK adapter without mutation authority or private-file parsing.
   --  @param Item Existing bounded adapter with an explicit evidence executable.
   --  @param Original Independently retained complete original integration context.
   --  @param Value Complete validated evidence on success, empty on failure.
   --  @param Result No decoded evidence authorizes recovery; separate current durable authority remains mandatory.

   type Restoration_State is (Unavailable_Restoration, Restored, Aborted, Intervention_Required);
   --  Native restoration results never certify a successful remediation.
   --  @enum Unavailable_Restoration No complete validated recovery result.
   --  @enum Restored Exact original source restored; remediation verification remains failed.
   --  @enum Aborted Recovery ended without a positive restoration claim.
   --  @enum Intervention_Required Native ownership is uncertain and requires intervention.
   type Recovery_Outcome is record
      State : Restoration_State := Unavailable_Restoration;
      Resulting_Source : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   --  Complete native recovery result after checking its exact retained bindings and authorization.
   --  @field State Explicit native terminal restoration state.
   --  @field Resulting_Source Native observed source, equal to the original baseline for Restored only.
   procedure Validate_Recovery_Capabilities
     (Response : Quality_Manager.Integrations.JSON_CLI.Response;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Require the published recovery contract and explicit command before dispatch.
   --  @param Response Native capabilities response.
   --  @param Result Missing or unsupported contracts refuse recovery without fallback.
   procedure Recover_Qualified
     (Item : Adapter; Expected : Quality_Manager.Recovery_Contracts.Binding;
      Response : out Quality_Manager.Integrations.JSON_CLI.Response; Timeout_Seconds : Positive := 3_600);
   --  Invoke the native owner through the existing bounded direct-argument process adapter.
   --  @param Item Configured native executable.
   --  @param Expected Independently retained recovery request; the emitted claim grants no mutation authority.
   --  @param Response Complete bounded response for independent decoding and durable reconciliation.
   --  @param Timeout_Seconds Finite native recovery deadline.
   procedure Decode_Recovery_Outcome
     (Response : Quality_Manager.Integrations.JSON_CLI.Response;
      Expected : Quality_Manager.Recovery_Contracts.Binding;
      Original : Quality_Manager.Integration_Contracts.Binding; Authorization_Id : String;
      Value : out Recovery_Outcome; Result : out Quality_Manager.Results.Operation_Result);
   --  Validate all 25 members and transport status against independently retained original evidence.
   --  @param Response Complete bounded native qualified-recovery-outcome-v1 response.
   --  @param Expected Independently prepared recovery request.
   --  @param Original Independently retained original integration context.
   --  @param Authorization_Id Exact independently retained recovery decision identity.
   --  @param Value Validated restoration only; empty on failure and never a passing remediation.
   --  @param Result Evidence validation result; negative restoration remains explicit in Value.State.

   procedure Decode_Snapshot
     (Response : Quality_Manager.Integrations.JSON_CLI.Response;
      Snapshot : out Task_Snapshot;
      Result   : out Quality_Manager.Results.Operation_Result);
   --  Perform Decode Snapshot.
   --  @param Response Response.
   --  @param Snapshot Snapshot.
   --  @param Result Result.

   procedure Validate_Execution
     (Snapshot : Task_Snapshot;
      Request  : Execution_Request;
      Result   : out Quality_Manager.Results.Operation_Result);
   --  Perform Validate Execution.
   --  @param Snapshot Snapshot.
   --  @param Request Request.
   --  @param Result Result.

private
   type Adapter is record
      Executable        : Ada.Strings.Unbounded.Unbounded_String;
      Evidence_Executable : Ada.Strings.Unbounded.Unbounded_String;
      Candidate_Evidence_Executable : Ada.Strings.Unbounded.Unbounded_String;
      Working_Directory : Ada.Strings.Unbounded.Unbounded_String;
      Environment       : Quality_Manager.Integrations.Processes.String_Vectors.Vector;
   end record;
end Quality_Manager.Integrations.Runner;
