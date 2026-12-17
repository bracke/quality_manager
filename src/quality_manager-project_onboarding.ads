with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Config;
with Quality_Manager.Identities;
with Quality_Manager.Native_Workflows;
with Quality_Manager.Policies;
with Quality_Manager.Results;
with Quality_Manager.Storage;

--  Persists project preferences and their history; preferences never authorize production or native execution.
package Quality_Manager.Project_Onboarding is
   --  Coordinator-owned onboarding metadata referencing authoritative AQ and existing native owner identities.
   type Preferences is record
      Mode : Quality_Manager.Config.Project_Mode := Quality_Manager.Config.Observe;
      Permissions : Quality_Manager.Policies.Permission_Map := [others => Quality_Manager.Policies.Allowed];
   end record;
   --  Requested project restrictions, intersected with the current global ceiling before use.
   --  @field Mode Observe by default; higher modes retain all independent execution and integration gates.
   --  @field Permissions Requested action ceiling; it cannot enlarge the global permission map.

   type Snapshot is private;
   --  Validated current preferences and append-only history head, empty when evidence is unavailable.
   function Ready (Value : Snapshot) return Boolean;
   --  Test whether current onboarding metadata is complete and consistent.
   --  @param Value Snapshot to inspect.
   --  @return True only for a complete persisted onboarding snapshot.
   function Mode (Value : Snapshot) return Quality_Manager.Config.Project_Mode;
   --  Inspect the saved mode, conservatively Observe for an empty snapshot.
   --  @param Value Snapshot to inspect.
   --  @return Saved project mode, without granting operational authority.
   function Revision (Value : Snapshot) return Interfaces.Unsigned_64;
   --  Inspect the revision used to fence concurrent preference changes.
   --  @param Value Snapshot to inspect.
   --  @return Current onboarding revision, or zero when absent.
   function Native_Identity (Value : Snapshot) return String;
   --  Inspect the existing owning SDK identity captured at onboarding.
   --  @param Value Snapshot to inspect.
   --  @return Original native owner identity, never an AQ UUID or source digest.

   procedure Register
     (Store : in out Quality_Manager.Storage.Store;
      Project : Quality_Manager.Identities.Project_Key;
      Native : Quality_Manager.Native_Workflows.Plan;
      Operation : String;
      Global_Mode : Quality_Manager.Config.Project_Mode;
      Global_Policy : Quality_Manager.Policies.Policy_Set;
      Value : out Snapshot;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Record Observe preferences from inspected existing native state; repeated registration preserves saved policy.
   --  @param Store Existing coordinator store matching the independently inspected native plan.
   --  @param Project Authoritative caller project key; no second discovery registry is created.
   --  @param Native Complete existing-state inspection from the supported owning SDK boundary.
   --  @param Operation Caller identity retained for exact replay.
   --  @param Global_Mode Current global mode ceiling.
   --  @param Global_Policy Current global permissions, never enlarged by onboarding.
   --  @param Value Current durable preferences on success.
   --  @param Result No native store, project source, model or service is changed.

   procedure Update
     (Store : in out Quality_Manager.Storage.Store;
      Project : Quality_Manager.Identities.Project_Key;
      Expected_Revision : Interfaces.Unsigned_64;
      Requested : Preferences;
      Operation : String;
      Global_Mode : Quality_Manager.Config.Project_Mode;
      Global_Policy : Quality_Manager.Policies.Policy_Set;
      Value : out Snapshot;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Atomically save bounded preferences and their history using an exact current revision fence.
   --  @param Store Existing writable coordinator store.
   --  @param Project Exact previously onboarded project key.
   --  @param Expected_Revision Revision observed before the requested update.
   --  @param Requested Project mode and permission restrictions; never an activation or task approval.
   --  @param Operation Exact replay identity; changed requests cannot reuse it.
   --  @param Global_Mode Current independently supplied global mode ceiling.
   --  @param Global_Policy Current global permission map.
   --  @param Value Current durable snapshot on success.
   --  @param Result Stale revisions and incompatible identities preserve current preferences and history.

   procedure Read
     (Store : in out Quality_Manager.Storage.Store;
      Project : Quality_Manager.Identities.Project_Key;
      Value : out Snapshot;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Read and validate current project preferences without changing observations or history.
   --  @param Store Existing coordinator store, writable or read-only.
   --  @param Project Exact authoritative project key.
   --  @param Value Current snapshot, empty on missing or inconsistent evidence.
   --  @param Result Missing onboarding metadata is explicit and grants no operational authority.

   procedure History
     (Store : in out Quality_Manager.Storage.Store;
      Project : Quality_Manager.Identities.Project_Key;
      Values : out Quality_Manager.Storage.Entity_Vectors.Vector;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Read the bounded append-only onboarding events for this exact project.
   --  @param Store Existing coordinator store.
   --  @param Project Exact authoritative project key.
   --  @param Values Original immutable events in their durable order.
   --  @param Result Overflow or inconsistent history is never a successful partial result.

   function Effective
     (Value : Snapshot;
      Global_Mode : Quality_Manager.Config.Project_Mode;
      Global_Policy : Quality_Manager.Policies.Policy_Set) return Quality_Manager.Policies.Policy_Set;
   --  Reapply the current global mode and permissions to the saved restrictions; all other approvals remain required.
   --  @param Value Validated saved project preferences.
   --  @param Global_Mode Current global mode ceiling, including later restrictions.
   --  @param Global_Policy Current global permissions.
   --  @return Bounded effective action map, denied when onboarding evidence is unavailable.
private
   type Snapshot is record
      Valid : Boolean := False;
      Saved : Preferences;
      Number : Interfaces.Unsigned_64 := 0;
      Native_Id : Ada.Strings.Unbounded.Unbounded_String;
      Head : Ada.Strings.Unbounded.Unbounded_String;
      Metadata_SHA256 : Ada.Strings.Unbounded.Unbounded_String;
      Evidence_SHA256 : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end Quality_Manager.Project_Onboarding;
