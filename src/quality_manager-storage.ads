with Quality_Manager.Resources.Estimates;
with Quality_Manager.Config;
with Ada.Containers.Indefinite_Ordered_Maps;
with Quality_Manager.Qualification;
with Ada.Finalization;
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with GNAT.Semaphores;
with Database;
with Database.Schema;
with Interfaces;
with Quality_Manager.Identities;
with Quality_Manager.Model;
with Quality_Manager.Journal;
with Quality_Manager.Results;
with Quality_Manager.Candidates;

--  Provides transactional persistent coordinator storage.
package Quality_Manager.Storage is
   --  Public contract for this Quality Manager unit.
   Current_Schema_Version : constant Positive := 3;
   --  Current Schema Version.

   type Record_Kind is
     (Metadata_Record,
      Project_Record,
      Cycle_Record,
      Work_Item_Record,
      Dispatch_Record,
      Attempt_Record,
      Lease_Record,
      Journal_Record,
      Approval_Record,
      Campaign_Record,
      Campaign_Target_Record,
      Release_Record,
      Verification_Record,
      Event_Record,
      Candidate_Record);
   --  Record Kind values.
   --  @enum Metadata_Record Metadata Record.
   --  @enum Project_Record Project Record.
   --  @enum Cycle_Record Cycle Record.
   --  @enum Work_Item_Record Work Item Record.
   --  @enum Dispatch_Record Dispatch Record.
   --  @enum Attempt_Record Attempt Record.
   --  @enum Lease_Record Lease Record.
   --  @enum Journal_Record Journal Record.
   --  @enum Approval_Record Approval Record.
   --  @enum Campaign_Record Campaign Record.
   --  @enum Campaign_Target_Record Campaign Target Record.
   --  @enum Release_Record Release Record.
   --  @enum Verification_Record Verification Record.
   --  @enum Event_Record Event Record.
   --  @enum Candidate_Record Exact active or retired candidate provenance for one work item.

   type Stored_Entity is record
      Internal_Id : Positive := 1;
      Kind        : Record_Kind := Metadata_Record;
      Entity_Key  : Ada.Strings.Unbounded.Unbounded_String;
      State       : Ada.Strings.Unbounded.Unbounded_String;
      Payload     : Ada.Strings.Unbounded.Unbounded_String;
      Terminal    : Boolean := False;
      Generation  : Interfaces.Unsigned_64 := 0;
   end record;
   --  Stored Entity record.
   --  @field Internal_Id Internal Id.
   --  @field Kind Kind.
   --  @field Entity_Key Entity Key.
   --  @field State State.
   --  @field Payload Payload.
   --  @field Terminal Terminal.
   --  @field Generation Generation.

   package Entity_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Stored_Entity);
   --  Entity Vectors container.

   type Store is limited private;
   --  Store domain value.

   procedure Open
     (Item     : in out Store;
      Path     : String;
      Writable : Boolean;
      Result   : out Quality_Manager.Results.Operation_Result;
      Upgrade_Schema : Boolean := False; Require_Existing : Boolean := False;
      Wait_For_Reader : Boolean := False);
   --  Perform Open.
   --  @param Item Item.
   --  @param Path Path.
   --  @param Writable Writable.
   --  @param Result Result.
   --  @param Upgrade_Schema Explicitly permit the atomic supported legacy metadata upgrade when writable.
   --  @param Require_Existing Refuse missing carriers without creating files or parent directories.
   --  @param Wait_For_Reader Allow a supervised writer to wait up to 15 seconds for a short observation.

   procedure Close
     (Item   : in out Store;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Perform Close.
   --  @param Item Item.
   --  @param Result Result.

   function Is_Open (Item : Store) return Boolean;
   --  Return Is Open.
   --  @param Item Item.
   --  @return Is Open result.
   function Identity (Item : Store) return String;
   --  Return Identity.
   --  @param Item Item.
   --  @return Identity result.
   function Location (Item : Store) return String;
   --  Inspect the normalized carrier path of an open store without granting access to native project state.
   --  @param Item Caller-owned open coordinator store.
   --  @return Absolute database path, or empty when closed.

   procedure Put
     (Item   : in out Store;
      Value  : Stored_Entity;
      Result : out Quality_Manager.Results.Operation_Result;
      Source_Binding : String := ""; Insert_Only : Boolean := False);
   --  @param Insert_Only Refuse even identical replays when claiming a unique operation.
   --  Persist an immutable entity and optional source binding in the same transaction.
   --  @param Source_Binding Canonical retained owner and finding evidence for a work record, or empty.
   --  @param Item Item.
   --  @param Value Value.
   --  @param Result Result.

   procedure Read_Source_Binding
     (Item : in out Store; Reference : String; Payload : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Resolve and validate an immutable source binding content address.
   --  @param Item Open coordinator store.
   --  @param Reference Frozen source-binding SHA-256 address.
   --  @param Payload Exact canonical owner and finding evidence JSON on success.
   --  @param Result Missing or changed content is never accepted.

   procedure Put_Current
     (Item   : in out Store;
      Value  : Stored_Entity;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Perform Put Current.
   --  @param Item Item.
   --  @param Value Value.
   --  @param Result Result.

   function Project_Record_Key (Project : Quality_Manager.Identities.Project_Key) return String;
   --  Resolve the existing framed coordinator project key without allocating a new identity.
   --  @param Project Authoritative AQ project identity and canonical path.
   --  @return Existing project record key used by observation and onboarding persistence.

   procedure Commit_Project_Onboarding
     (Item : in out Store; Project : Quality_Manager.Identities.Project_Key;
      Expected_Metadata_SHA256, Metadata_JSON, Event_Key, Event_JSON, Request_SHA256 : String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Atomically replace one fenced onboarding value and append its exact immutable event.
   --  @param Item Existing writable coordinator store.
   --  @param Project Exact project key; existing observations and unrelated metadata are preserved.
   --  @param Expected_Metadata_SHA256 Previous canonical onboarding content hash, or empty for first registration.
   --  @param Metadata_JSON Validated configuration-only onboarding object from the owning coordinator facade.
   --  @param Event_Key Exact retained operation key, never a native record identifier.
   --  @param Event_JSON Immutable configuration history event for this operation.
   --  @param Request_SHA256 Exact request binding used to distinguish replay from operation substitution.
   --  @param Result Stale metadata, changed replay and storage failures publish neither half of the operation.

   procedure Read_Onboarding_Content
     (Item : in out Store; Reference : String; Payload : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Resolve exact onboarding content through the existing bounded immutable blob storage.
   --  @param Item Existing coordinator store.
   --  @param Reference Full SHA-256 reference retained in project metadata or its history event.
   --  @param Payload Original complete onboarding JSON, empty on missing or inconsistent data.
   --  @param Result Every chunk and the complete content hash must validate.

   procedure Read
     (Item       : in out Store;
      Entity_Key : String;
      Value      : out Stored_Entity;
      Result     : out Quality_Manager.Results.Operation_Result);
   --  Perform Read.
   --  @param Item Item.
   --  @param Entity_Key Entity Key.
   --  @param Value Value.
   --  @param Result Result.

   procedure List
     (Item    : in out Store;
      Kind    : Record_Kind;
      Values  : out Entity_Vectors.Vector;
      Maximum : Positive;
      Result  : out Quality_Manager.Results.Operation_Result);
   --  Perform List.
   --  @param Item Item.
   --  @param Kind Kind.
   --  @param Values Values.
   --  @param Maximum Maximum.
   --  @param Result Result.

   procedure Transition_Work
     (Item           : in out Store;
      Work_Key       : String;
      Expected_State : Quality_Manager.Model.Work_State;
      New_State      : Quality_Manager.Model.Work_State;
      Event_Key      : String;
      Cause          : String;
      Evidence       : String;
      Result         : out Quality_Manager.Results.Operation_Result);
   --  Perform Transition Work.
   --  @param Item Item.
   --  @param Work_Key Work Key.
   --  @param Expected_State Expected State.
   --  @param New_State New State.
   --  @param Event_Key Event Key.
   --  @param Cause Cause.
   --  @param Evidence Evidence.
   --  @param Result Result.

   type Correction_Permit is private;
   --  Only the correction coordinator can complete an independently rejected export.

   procedure Advance_Candidate
     (Item : in out Store;
      Value : Quality_Manager.Candidates.Evidence;
      Expected_State, New_State : Quality_Manager.Model.Work_State;
      Expected_Generation : Interfaces.Unsigned_64;
      Lease_Owner : String;
      Lease_Generation, Now : Interfaces.Unsigned_64;
      Cause : String;
      Result : out Quality_Manager.Results.Operation_Result;
      Permit : access constant Correction_Permit := null;
      Restart_Verification : Boolean := False;
      New_Measurement : Boolean := False);
   --  Atomically fence, validate and retain candidate progress, work state and immutable history.
   --  Blocked -> Queued preserves the original evidence and attempt journal.
   --  @param New_Measurement Append a later completed measurement for the identical unqualified subject.
   --  @param Restart_Verification Reclaim identical pending assessment or verification evidence after expiry.
   --  @param Permit Required for a rejected export after native reset. Ordinary callers leave this absent.
   --  @param Item Writable store.
   --  @param Value Exact monotonically extended evidence.
   --  @param Expected_State Expected current work state.
   --  @param New_State Requested state, validated by the existing transition validator.
   --  @param Expected_Generation Expected current work generation.
   --  @param Lease_Owner Current project lease owner.
   --  @param Lease_Generation Exact project fence.
   --  @param Now Caller clock, never earlier than the producer clock for lease checks.
   --  @param Cause Bounded diagnostic explaining this progress.
   --  @param Result Success only after commit or exact immutable replay.

   type Candidate_Fence is record
      Cause : Ada.Strings.Unbounded.Unbounded_String;
      Owner : Ada.Strings.Unbounded.Unbounded_String;
      Generation : Interfaces.Unsigned_64 := 0;
   end record;
   --  Exact lease in the retained candidate event. This receipt never renews authority.

   procedure Read_Candidate
     (Item : in out Store;
      Work_Key : String;
      Value : out Quality_Manager.Candidates.Evidence;
      Result : out Quality_Manager.Results.Operation_Result;
      Fence : access Candidate_Fence := null);
   --  Read candidate evidence and its owning work in one consistent snapshot.
   --  @param Fence Optional retained owner and generation. Consumers must also verify the live lease.
   --  @param Item Open store.
   --  @param Work_Key Owning work identity.
   --  @param Value Validated references, empty on failure.
   --  @param Result Missing or mismatched evidence is never success.

   procedure Read_Retired_Candidate
     (Item : in out Store; Work_Key, Subject : String;
      Value : out Quality_Manager.Candidates.Evidence;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Inspect an exact retired unexported observation without granting current candidate authority.
   --  @param Item Open store; a consistent read-only snapshot is used.
   --  @param Work_Key Owning work identity, checked against its retained immutable payload.
   --  @param Subject Exact Candidates.Subject_Digest of the original observation.
   --  @param Value Original validated evidence, empty on failure.
   --  @param Result Missing, substituted or nonterminal history is never success.

   procedure Record_Qualification
     (Item : in out Store; Payload : String; Now : Interfaces.Unsigned_64;
      Digest : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Atomically retain the complete passing predicate and receipt under the current exact work and project fence.
   --  @param Item Writable coordinator store.
   --  @param Payload Complete trusted candidate-qualification-v1 owner-adapter evidence, never model assertions.
   --  @param Now Caller clock; the producer clock also bounds every validity and lease check.
   --  @param Digest Exact retained complete-evidence identity, absent on failure; not an integration capability.
   --  @param Result Commit or exact replay result; missing, stale or unresolved gates never publish a receipt.
   procedure Read_Qualification
     (Item : in out Store; Digest : String; Payload : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Inspect historical complete qualification in one snapshot, including after its authorization window expired.
   --  @param Item Open store.
   --  @param Digest Exact complete qualification identity.
   --  @param Payload Reassembled immutable evidence, empty on failure; consumers must recheck current authority.
   --  @param Result Integrity and historical predicate result, never fresh integration authorization.

   procedure Prepare_Qualified_Integration
     (Item : in out Store; Context : String; Now : Interfaces.Unsigned_64;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Atomically retain complete trusted integration-context-v1 evidence under its exact existing project fence.
   --  @param Item Writable coordinator store.
   --  @param Context Complete independently captured inventories, policies, grants and native descriptor.
   --  @param Now Caller clock; current producer time independently bounds every decision.
   --  @param Result No intent is retained unless current complete qualification and protection checks pass.
   type Assessment_Lease is record
      Owner : Ada.Strings.Unbounded.Unbounded_String;
      Generation : Interfaces.Unsigned_64;
      Seconds : Positive;
   end record;
   --  The coordinator lease held before dispatch and reacquired before adoption.

   procedure With_Assessment_Reservation
     (Item : in out Store; Project : Quality_Manager.Identities.Project_Key;
      Work_Id : String; Operation : Quality_Manager.Identities.Operation_Id;
      Lease : in out Assessment_Lease; Work : not null access procedure;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Reserve project execution and integration during a durable producer call.
   --  A stale fence or changed journal, project or work row refuses adoption.
   --  Generation zero on return means the global lease was relinquished.

   procedure With_Independent_Writer
     (Item : in out Store; Work : not null access procedure;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Release the database process lock across a bounded independent writer, then reopen the same installation.
   --  @param Item Open writable store whose committed intent precedes external work.
   --  @param Work Existing bounded external invocation; must not re-enter this store or retain a transaction.
   --  @param Result Close/reopen and installation identity result; the caller checks the callback's outcome.
   procedure Authorize_Qualified_Integration
     (Item : in out Store; Request : String; Now : Interfaces.Unsigned_64;
      Reply : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Admit only an exact already prepared native request; recheck current qualifications, grants and fencing.
   --  @param Item Writable independent authority store; never opens or invokes the governed native project.
   --  @param Request Untrusted qualified-integration-request-v1 envelope.
   --  @param Now Caller clock, never earlier than current producer time.
   --  @param Reply Original immutable native decision on success, empty on every refusal.
   --  @param Result Success only after atomic durable admission or still-authorized exact replay.
   procedure Read_Integration_Context
     (Item : in out Store; Operation : String; Context : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Inspect the exact complete prepared context without granting integration authority.
   --  @param Item Open coordinator store.
   --  @param Operation Explicit native integration operation; no latest lookup occurs.
   --  @param Context Immutable integration-context-v1 evidence, empty on failure.
   --  @param Result Header, chunk and SHA-256 integrity result only; current admission remains mandatory.
   procedure Record_Integration_Outcome
     (Item : in out Store; Operation, Payload : String; Result : out Quality_Manager.Results.Operation_Result);
   --  Retain exact validated native application evidence independently of subsequent verification or recovery.
   --  @param Item Writable coordinator store.
   --  @param Operation Explicit native integration operation with a prepared context and durable authority admission.
   --  @param Payload Complete native qualified-integration-outcome-v1 response; never a model completion claim.
   --  @param Result Atomic immutable publication or exact replay; historical retention grants no new apply authority.
   procedure Read_Work_Integration_Context
     (Item : in out Store; Work_Id : String; Context : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Resolve the sole prepared integration for the exact current candidate qualification, without latest selection.
   --  @param Item Open coordinator store.
   --  @param Work_Id Exact durable work identity.
   --  @param Context Complete immutable prepared context, empty when absent or inconsistent.
   --  @param Result Reference integrity only; fresh admission is still required before invocation.
   procedure Read_Integration_Outcome
     (Item : in out Store; Operation : String; Payload : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Read exact immutable application evidence without invoking native integration or refreshing authority.
   --  @param Item Open coordinator store.
   --  @param Operation Explicit native integration operation.
   --  @param Payload Complete validated retained native response, empty on failure.
   --  @param Result Exact context, header, chunk and native provenance validation result.

   procedure Prepare_Qualified_Recovery
     (Item : in out Store; Context : String; Now : Interfaces.Unsigned_64;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Retain trusted complete recovery context only after resolving an actual failed independent verification.
   --  @param Item Writable coordinator store.
   --  @param Context Complete recovery-context-v1 owner-adapter evidence, never model assertions.
   --  @param Now Caller clock; current producer time independently bounds admission.
   --  @param Result Requires a separate recovery approval, current policy and live project recovery fence.
   procedure Authorize_Qualified_Recovery
     (Item : in out Store; Request : String; Now : Interfaces.Unsigned_64;
      Reply : out Ada.Strings.Unbounded.Unbounded_String; Result : out Quality_Manager.Results.Operation_Result);
   --  Independently authorize only an exact already prepared native recovery request.
   --  @param Item Independent coordinator store; this operation never opens the governed native project.
   --  @param Request Untrusted qualified-recovery-request-v1 envelope.
   --  @param Now Caller clock, never earlier than current producer time.
   --  @param Reply Original immutable recovery authorization on success; empty on failure.
   --  @param Result Every decision rechecks current subject, failed verification, approval and fenced ownership.
   procedure Read_Recovery_Context
     (Item : in out Store; Operation : String; Context : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Inspect the exact retained recovery context without granting mutation authority.
   --  @param Item Open coordinator store.
   --  @param Operation Explicit native recovery operation; no latest lookup occurs.
   --  @param Context Complete immutable recovery-context-v1, empty on failure.
   --  @param Result Historical header, chunk and SHA-256 integrity only.
   procedure Read_Recovery_Authorization
     (Item : in out Store; Operation : String; Reply, Authorization_Id : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Read the exact historical independent decision without checking or extending its mutation deadline.
   --  @param Item Open coordinator store.
   --  @param Operation Explicit native recovery operation.
   --  @param Reply Original complete immutable authorization JSON, empty on failure.
   --  @param Authorization_Id Validated original decision identity, empty on failure; never a mutation permit.
   --  @param Result Historical header, interval, context and digest integrity; no new authority is granted.
   procedure Record_Recovery_Outcome
     (Item : in out Store; Operation, Payload : String; Exit_Status : Integer;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Atomically retain an exact native recovery result after independent request and historical decision checks.
   --  @param Item Writable coordinator store.
   --  @param Operation Explicit journaled native recovery operation.
   --  @param Payload Complete native qualified-recovery-outcome-v1 stdout, preserved byte for byte.
   --  @param Exit_Status Original native process result; zero for restored, six for a negative terminal result.
   --  @param Result Immutable publication or exact replay only; remediation verification remains failed.
   procedure Read_Recovery_Outcome
     (Item : in out Store; Operation : String; Payload : out Ada.Strings.Unbounded.Unbounded_String;
      Exit_Status : out Integer; Result : out Quality_Manager.Results.Operation_Result);
   --  Read and validate exact historical recovery output without invoking the native owner or renewing grants.
   --  @param Item Open coordinator store.
   --  @param Operation Explicit native recovery operation.
   --  @param Payload Complete original native stdout, empty on failure.
   --  @param Exit_Status Original terminal process status, minus one on failure.
   --  @param Result Context, decision, journal, transport and all native outcome bindings must agree.
   procedure Read_Work_Recovery_Context
     (Item : in out Store; Work_Id : String; Context : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Resolve the sole prepared recovery for this work's exact original integration and final failed verification.
   --  @param Item Open coordinator store.
   --  @param Work_Id Exact existing remediation work identity.
   --  @param Context Complete immutable prepared recovery context, empty when absent or inconsistent.
   --  @param Result Reference integrity only; a prepared context never replaces fresh independent mutation admission.

   procedure Complete_Cycle
     (Item           : in out Store;
      Cycle_Key      : String;
      Expected_State : Quality_Manager.Model.Work_State;
      Event_Key      : String;
      Cause          : String;
      Evidence       : String;
      Result         : out Quality_Manager.Results.Operation_Result);
   --  Perform Complete Cycle.
   --  @param Item Item.
   --  @param Cycle_Key Cycle Key.
   --  @param Expected_State Expected State.
   --  @param Event_Key Event Key.
   --  @param Cause Cause.
   --  @param Evidence Evidence.
   --  @param Result Result.

   procedure Explain_Capacity
     (Item : in out Store; Job : String; Reply : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Results.Operation_Result);
   --  Read the most recent scheduling decision and current reservation in one snapshot.
   --  @param Item Coordinator store.
   --  @param Job Expected work, project and class digest.
   --  @param Reply Versioned JSON or empty on failure.
   --  @param Result Evidence only. Never grants dispatch authority.

   type Capacity_Action is (Reserve_Capacity, Check_Capacity, Release_Capacity);
   --  A release requires independent confirmation that the worker has stopped.

   type Capacity_Request is record
      Policy : Config.Production_Options;
      Observation : Resources.Snapshot;
      Root, Model_Id : Ada.Strings.Unbounded.Unbounded_String;
      Work : Resources.Estimates.Work_Class := Resources.Estimates.Assessment;
      Scratch : Resources.Measurement;
      Workers : Positive := 1;
   end record;
   --  Trusted sampling inputs for reservation. Identity fields come from the work plan.

   procedure Capacity_Lease
     (Item : in out Store; Action : Capacity_Action; Job, Owner : String;
      Expires : Resources.Amount; Fence : in out Resources.Amount;
      Result : out Results.Operation_Result; Request : Capacity_Request := (others => <>);
      Fresh_Only : Boolean := False);
   --  Serialize capacity checks and ownership changes in a coordinator transaction.
   --  @param Item Coordinator for the whole host.
   --  @param Action Reserve, check a live fence or release stopped work.
   --  @param Job Stable SHA-256 identity of the work and execution plan.
   --  @param Owner Exact SHA-256 worker session identity.
   --  @param Expires Absolute UTC expiry, retained for replay and fencing.
   --  @param Fence Zero for a new claim, otherwise the generation from the claim.
   --  @param Result No capacity is granted on any failure.
   --  @param Fresh_Only Reject live replay when selecting new work after restart.
   --  @param Request Required for claims. Rechecked under the write lock.

   procedure Acquire_Lease
     (Item               : in out Store;
      Resource_Key       : String;
      Owner              : String;
      Expected_Generation : Interfaces.Unsigned_64;
      New_Generation     : Interfaces.Unsigned_64;
      Expires_At         : Interfaces.Unsigned_64;
      Result             : out Quality_Manager.Results.Operation_Result);
   --  Perform Acquire Lease.
   --  @param Item Item.
   --  @param Resource_Key Resource Key.
   --  @param Owner Owner.
   --  @param Expected_Generation Expected Generation.
   --  @param New_Generation New Generation.
   --  @param Expires_At Expires At.
   --  @param Result Result.

   procedure Acquire_Exclusive_Lease
     (Item         : in out Store;
      Resource_Key : String;
      Owner        : String;
      Now          : Interfaces.Unsigned_64;
      Expires_At   : Interfaces.Unsigned_64;
      Generation   : in out Interfaces.Unsigned_64;
      Result       : out Quality_Manager.Results.Operation_Result);
   --  Perform Acquire Exclusive Lease.
   --  @param Item Item.
   --  @param Resource_Key Resource Key.
   --  @param Owner Owner.
   --  @param Now Now.
   --  @param Expires_At Expires At.
   --  @param Generation Generation.
   --  @param Result Result.

   procedure Release_Lease
     (Item         : in out Store;
      Resource_Key : String;
      Owner        : String;
      Generation   : Interfaces.Unsigned_64;
      Result       : out Quality_Manager.Results.Operation_Result);
   --  Perform Release Lease.
   --  @param Item Item.
   --  @param Resource_Key Resource Key.
   --  @param Owner Owner.
   --  @param Generation Generation.
   --  @param Result Result.

   procedure Renew_Exclusive_Lease
     (Item : in out Store; Resource_Key, Owner : String;
      Generation, Now, Expires_At : Interfaces.Unsigned_64;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Extend a live ownership epoch without changing its fencing generation. Never reacquire an expired lease.

   procedure Prepare_Operation
     (Item           : in out Store;
      Operation      : Quality_Manager.Identities.Operation_Id;
      Operation_Kind : String;
      Intent         : String;
      External_Id    : String;
      Result         : out Quality_Manager.Results.Operation_Result;
      Request_Binding : String := "";
      Request_Context : String := "");
   --  Perform Prepare Operation.
   --  @param Item Item.
   --  @param Operation Operation.
   --  @param Operation_Kind Operation Kind.
   --  @param Intent Intent.
   --  @param External_Id External Id.
   --  @param Result Result.
   --  @param Request_Binding Optional exact single-line request retained atomically with the prepared intent.
   --  @param Request_Context Optional single-line coordinator context for restoring the original caller request.

   procedure Advance_Operation
     (Item           : in out Store;
      Operation      : Quality_Manager.Identities.Operation_Id;
      Expected_State : Quality_Manager.Journal.Journal_State;
      New_State      : Quality_Manager.Journal.Journal_State;
      External_Id    : String;
      Diagnostic     : String;
      Result         : out Quality_Manager.Results.Operation_Result);
   --  Perform Advance Operation.
   --  @param Item Item.
   --  @param Operation Operation.
   --  @param Expected_State Expected State.
   --  @param New_State New State.
   --  @param External_Id External Id.
   --  @param Diagnostic Diagnostic.
   --  @param Result Result.

   type Operation_Binding_Kind is (Producer_Request, Caller_Context);
   --  Immutable documents retained with an operation intent.
   --  @enum Producer_Request Exact producer request envelope.
   --  @enum Caller_Context Original coordinator assessment context.
   procedure Read_Operation_Binding
     (Item : in out Store; Operation : Quality_Manager.Identities.Operation_Id;
      Kind : Operation_Binding_Kind; Value : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Reassemble bounded immutable chunks and verify their framed SHA-256 reference in one read transaction.
   --  @param Item Coordinator database.
   --  @param Operation Original journal identity.
   --  @param Kind Document to resolve.
   --  @param Value Original UTF-8 bytes, or empty on failure.
   --  @param Result Explicit storage or integrity result.

   procedure Recovery_Entries
     (Item    : in out Store;
      Entries : out Entity_Vectors.Vector;
      Maximum : Positive;
      Result  : out Quality_Manager.Results.Operation_Result);
   --  Perform Recovery Entries.
   --  @param Item Item.
   --  @param Entries Entries.
   --  @param Maximum Maximum.
   --  @param Result Result.

   type Portfolio_Reservation is private;
   --  Only the portfolio scheduler can issue a reservation.
   procedure Check_Reservation
     (Item : in out Store; Held : Portfolio_Reservation; Work, Resource, Owner : String;
      Generation, Expires : Interfaces.Unsigned_64; Result : out Results.Operation_Result);
   --  Match queued work and all live lease generations before dispatch.

   procedure Read_Impact
     (Item : in out Store; Project : Identities.Project_Key; Evidence : Qualification.Witness;
      Document : out Ada.Strings.Unbounded.Unbounded_String; Result : out Results.Operation_Result);
   --  Read the independently retained consumer report for a current portfolio witness.

private
   type Correction_Permit is record
      Authorized : Boolean := False;
   end record;
   package Fences is new Ada.Containers.Indefinite_Ordered_Maps
     (String, Interfaces.Unsigned_64, "=" => Interfaces."=");
   type Portfolio_Reservation is record
      Coordinator, Job, Owner, Primary : Ada.Strings.Unbounded.Unbounded_String;
      Generation : Positive := 1;
      Dispatchable : Boolean := False;
      Borrowed_Primary : Boolean := False;
      Keys : Fences.Map;
   end record;
   type Lease_Action is (Claim, Verify, Relinquish);
   procedure Portfolio_Leases
     (Item : in out Store; Action : Lease_Action; Graph : Positive; Owner : String;
      Expires : Interfaces.Unsigned_64; Keys : in out Fences.Map; Result : out Results.Operation_Result);
   function Fence_Binding (Owner : String; Keys : Fences.Map) return String;

   procedure Save_Impact
     (Item : in out Store; Project : Identities.Project_Key; Evidence : Qualification.Witness;
      Generation : Positive; Document : String; Result : out Results.Operation_Result);
   procedure Inbox_Event
     (Item : in out Store; Id : String; Save : Boolean; Data : in out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result; Stage : Boolean := False);
   procedure Graph_Generation
     (Item : in out Store; Generation : Positive; Save : Boolean;
      Data : in out Ada.Strings.Unbounded.Unbounded_String; Result : out Quality_Manager.Results.Operation_Result);

   procedure Put_Project_Observation
     (Item : in out Store; Value : Stored_Entity; Result : out Quality_Manager.Results.Operation_Result);
   --  Merge only owned observation fields in the current project transaction; preserve other project metadata.
   --  @param Item Existing coordinator store.
   --  @param Value Typed project observation encoded by the owning record facade.
   --  @param Result Inconsistent identities or metadata are preserved and refused.

   type Store is new Ada.Finalization.Limited_Controlled with record
      Gate     : aliased GNAT.Semaphores.Binary_Semaphore (True, GNAT.Semaphores.Default_Ceiling);
      DB       : Database.Handle;
      Table    : Database.Schema.Table_Schema;
      Opened   : Boolean := False;
      Writable : Boolean := False;
      Store_Id : Ada.Strings.Unbounded.Unbounded_String;
      Store_Path : Ada.Strings.Unbounded.Unbounded_String;
      Next_Id  : Positive := 1;
   end record;

   overriding procedure Finalize (Item : in out Store);
   --  Close the underlying database handle during controlled finalization.
   --  @param Item Store being finalized.
end Quality_Manager.Storage;
