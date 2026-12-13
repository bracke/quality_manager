with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Quality_Manager.Identities;
with Quality_Manager.Integrations.Quality;
with Quality_Manager.Journal;
with Quality_Manager.Results;
with Quality_Manager.Storage;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Policies;
with Quality_Manager.Recovery_Contexts;

--  Reconciles interrupted coordinator and upstream operations.
package Quality_Manager.Recovery is
   --  Public contract for this Quality Manager unit.
   type Recovery_Item is record
      Operation_Key : Ada.Strings.Unbounded.Unbounded_String;
      State         : Quality_Manager.Journal.Journal_State;
      Action        : Quality_Manager.Journal.Recovery_Action;
   end record;
   --  Recovery Item record.
   --  @field Operation_Key Operation Key.
   --  @field State State.
   --  @field Action Action.

   package Recovery_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Recovery_Item);
   --  Recovery Vectors container.

   procedure Describe_Qualified
     (Store : in out Quality_Manager.Storage.Store; Runner : Quality_Manager.Integrations.Runner.Adapter;
      Work_Id, Recovery_Operation, Recovery_Approval : String;
      Global_Policy, Project_Policy : Quality_Manager.Policies.Policy_Set;
      Value : out Quality_Manager.Recovery_Contexts.Context; Result : out Quality_Manager.Results.Operation_Result);
   --  Capture an exact draft recovery context through independent coordinator records and the read-only native SDK.
   --  @param Store Open coordinator store with a separately acquired live project recovery lease.
   --  @param Runner Existing native adapter with an explicit qualified SDK evidence executable.
   --  @param Work_Id Exact existing failed remediation.
   --  @param Recovery_Operation Explicit distinct stable recovery operation.
   --  @param Recovery_Approval Proposed separate operator approval identity; no approval is inferred or created.
   --  @param Global_Policy Explicit current complete global policy.
   --  @param Project_Policy Explicit current complete project restrictions.
   --  @param Value Complete draft for exact digest approval, empty on failure; never a mutation permit.
   --  @param Result Evidence capture only; durable preparation and independent live admission remain mandatory.

   procedure Reconstruct
     (Store   : in out Quality_Manager.Storage.Store;
      Maximum : Positive;
      Work    : out Recovery_Vectors.Vector;
      Result  : out Quality_Manager.Results.Operation_Result);
   --  Perform Reconstruct.
   --  @param Store Store.
   --  @param Maximum Maximum.
   --  @param Work Work.
   --  @param Result Result.

   procedure Reconcile_Assessment
     (Store     : in out Quality_Manager.Storage.Store;
      Quality   : Quality_Manager.Integrations.Quality.Adapter;
      Operation : Quality_Manager.Identities.Operation_Id;
      Run       : Positive;
      Result    : out Quality_Manager.Results.Operation_Result);
   --  Perform Reconcile Assessment.
   --  @param Store Store.
   --  @param Quality Quality.
   --  @param Operation Operation.
   --  @param Run Run.
   --  @param Result Result.
end Quality_Manager.Recovery;
