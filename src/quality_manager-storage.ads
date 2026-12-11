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
   --  @enum Candidate_Record Exact candidate provenance and qualification progress for one work item.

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
      Upgrade_Schema : Boolean := False);
   --  Perform Open.
   --  @param Item Item.
   --  @param Path Path.
   --  @param Writable Writable.
   --  @param Result Result.
   --  @param Upgrade_Schema Explicitly permit the atomic supported legacy metadata upgrade when writable.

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

   procedure Put
     (Item   : in out Store;
      Value  : Stored_Entity;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Perform Put.
   --  @param Item Item.
   --  @param Value Value.
   --  @param Result Result.

   procedure Put_Current
     (Item   : in out Store;
      Value  : Stored_Entity;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Perform Put Current.
   --  @param Item Item.
   --  @param Value Value.
   --  @param Result Result.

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

   procedure Advance_Candidate
     (Item : in out Store;
      Value : Quality_Manager.Candidates.Evidence;
      Expected_State, New_State : Quality_Manager.Model.Work_State;
      Expected_Generation : Interfaces.Unsigned_64;
      Lease_Owner : String;
      Lease_Generation, Now : Interfaces.Unsigned_64;
      Cause : String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Atomically fence, validate and retain candidate progress, work state and immutable history.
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

   procedure Read_Candidate
     (Item : in out Store;
      Work_Key : String;
      Value : out Quality_Manager.Candidates.Evidence;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Read candidate evidence and its owning work in one consistent snapshot.
   --  @param Item Open store.
   --  @param Work_Key Owning work identity.
   --  @param Value Validated references, empty on failure.
   --  @param Result Missing or mismatched evidence is never success.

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

private
   type Store is new Ada.Finalization.Limited_Controlled with record
      Gate     : aliased GNAT.Semaphores.Binary_Semaphore (True, GNAT.Semaphores.Default_Ceiling);
      DB       : Database.Handle;
      Table    : Database.Schema.Table_Schema;
      Opened   : Boolean := False;
      Writable : Boolean := False;
      Store_Id : Ada.Strings.Unbounded.Unbounded_String;
      Next_Id  : Positive := 1;
   end record;

   overriding procedure Finalize (Item : in out Store);
   --  Close the underlying database handle during controlled finalization.
   --  @param Item Store being finalized.
end Quality_Manager.Storage;
