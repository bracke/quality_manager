with Interfaces;
with Quality_Manager.Identities;

--  Consumes the versioned producer-owned durable assessment service.
package Quality_Manager.Integrations.Quality.Operations is
   type Binding is private;
   --  Complete immutable producer request, including opaque dependency and profile identities.
   type Operation_State is
     (Absent_State, Prepared_State, Running_State, Interrupted_State, Recovering_State,
      Completed_State, Failed_State, Cancelled_State);
   --  Lifecycle classification, independent of indicator compliance.
   --  @enum Absent_State No producer allocation exists.
   --  @enum Prepared_State An allocation awaits execution.
   --  @enum Running_State A fenced worker owns execution.
   --  @enum Interrupted_State Prior execution lost ownership.
   --  @enum Recovering_State A new fenced worker owns reconciliation.
   --  @enum Completed_State Assessment evidence was published.
   --  @enum Failed_State Execution failed explicitly.
   --  @enum Cancelled_State Cancellation was reconciled.
   type Snapshot is record
      State : Operation_State := Absent_State;
      Run : Natural := 0;
      Fence : Interfaces.Unsigned_64 := 0;
   end record;
   --  Validated operation receipt bound to one exact request.
   --  @field State Producer lifecycle state.
   --  @field Run Original authoritative assessment identity; zero only for absence.
   --  @field Fence Exact unsigned producer ownership generation.

   procedure Decode_Request (Text : String; Value : out Binding; Result : out Results.Operation_Result);
   --  Validate every mandatory request field and retain its canonical envelope.
   --  @param Text Producer request envelope.
   --  @param Value Complete binding, or an absent value on failure.
   --  @param Result Explicit compatibility result.
   function Encoded (Value : Binding) return String;
   --  Return the exact canonical request retained for subsequent invocation.
   --  @param Value Validated request.
   --  @return Compact request envelope, or empty for an absent binding.
   function Digest (Value : Binding) return String;
   --  Return the version-1 length-framed request SHA-256.
   --  @param Value Validated request.
   --  @return Canonical digest, or empty for an absent binding.
   function Source_Fingerprint (Value : Binding) return String;
   --  Read the producer's opaque source identity without computing or normalizing it.
   --  @param Value Validated complete binding.
   --  @return Owner source fingerprint, or empty for an absent binding.
   function Matches
     (Value : Binding; Project : Identities.Project_Key;
      Operation, Attempt, Source, Policy, Toolchain : String) return Boolean;
   --  Check owner bindings against the coordinator's immutable intent without trimming bytes.
   --  @param Value Producer request.
   --  @param Project Expected database, project and canonical path.
   --  @param Operation Namespaced caller identity.
   --  @param Attempt Original logical attempt identity.
   --  @param Source Expected source fingerprint.
   --  @param Policy Expected effective policy fingerprint.
   --  @param Toolchain Expected selected-toolchain fingerprint.
   --  @return Whether every expected binding matches a complete request.
   procedure Decode_Receipt
     (Text, Command : String; Expected : Binding; Value : out Snapshot;
      Result : out Results.Operation_Result);
   --  Refuse incomplete, unknown or mismatched operation evidence.
   --  @param Text Producer receipt envelope.
   --  @param Command Exact requested action.
   --  @param Expected Original persisted request.
   --  @param Value Validated lifecycle and run.
   --  @param Result Explicit compatibility result.
   procedure Capabilities (Item : Adapter; Result : out Results.Operation_Result);
   --  Require the supported six-action contract without opening a producer database.
   --  @param Item Configured producer adapter.
   --  @param Result Capability compatibility result.
   procedure Bind_Request
     (Item : Adapter; Project : Positive; Operation, Attempt, Profile : String;
      Value : out Binding; Result : out Results.Operation_Result);
   --  Ask the producer to derive opaque bindings without allocating work.
   --  @param Item Configured producer adapter.
   --  @param Project Registered producer project identity.
   --  @param Operation Namespaced caller identity.
   --  @param Attempt Original logical attempt identity.
   --  @param Profile Selected effective policy overlay.
   --  @param Value Complete producer request.
   --  @param Result Transport and compatibility result.
   procedure Lookup
     (Item : Adapter; Expected : Binding; Value : out Snapshot; Result : out Results.Operation_Result);
   --  Resolve the original operation without allocating a run.
   --  @param Item Configured producer adapter.
   --  @param Expected Exact persisted request.
   --  @param Value Validated state, including explicit absence.
   --  @param Result Transport and compatibility result.
   procedure Execute
     (Item : Adapter; Expected : Binding; Worker, Profile : String; Recover : Boolean;
      Value : out Snapshot; Result : out Results.Operation_Result);
   --  Start or reconcile the original request through the existing producer executor.
   --  @param Item Configured producer adapter.
   --  @param Expected Exact persisted request.
   --  @param Worker Present lease-holder identity.
   --  @param Profile Original selected policy overlay.
   --  @param Recover True to reconcile an existing allocation.
   --  @param Value Validated state and original assessment run.
   --  @param Result Transport and explicit lifecycle result.
private
   type Binding_Field is
     (Version_Field, Operation_Field, Database_Field, Project_Field, Path_Field, Scope_Field,
      Scope_Identity_Field, Manifest_Field, Source_Field, Policy_Field, Toolchain_Field,
      Dependency_Field, Profile_Field, Attempt_Field);
   type Field_Values is array (Binding_Field) of Ada.Strings.Unbounded.Unbounded_String;
   type Binding is record
      Fields : Field_Values;
      Document : Ada.Strings.Unbounded.Unbounded_String;
      SHA256 : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end Quality_Manager.Integrations.Quality.Operations;
