with Interfaces;
with Quality_Manager.Identities;
with Quality_Manager.Integrations.Improve;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Model;
with Quality_Manager.Results;
with Quality_Manager.Storage;
with Quality_Manager.Storage.Schema;
with Quality_Manager.Integration_Contexts;
with Quality_Manager.Recovery_Contexts;

--  Publishes, executes, and integrates authorized remediation tasks.
package Quality_Manager.Dispatch is
   --  Public contract for this Quality Manager unit.
   function Operation_Name
     (Operation : Quality_Manager.Identities.Operation_Id) return String;
   --  Return Operation Name.
   --  @param Operation Operation.
   --  @return Operation Name result.

   function Coordinator_State
     (State : Quality_Manager.Integrations.Runner.Execution_State)
      return Quality_Manager.Model.Work_State;
   --  Return Coordinator State.
   --  @param State State.
   --  @return Coordinator State result.

   procedure Next_Execution_Attempt
     (Store          : in out Quality_Manager.Storage.Store;
      Dispatch_Id    : String;
      Attempt_Number : out Positive;
      Operation      : out Quality_Manager.Identities.Operation_Id;
      Result         : out Quality_Manager.Results.Operation_Result);
   --  Resolve the restart-stable identity for the next uncompleted native attempt.

   procedure Abort_Preflight
     (Store : in out Quality_Manager.Storage.Store; Dispatch_Id : String;
      Request : Quality_Manager.Integrations.Runner.Execution_Request; Receipt : String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Caller holds the native writer and coordinator lease and has proven
   --  a terminal preflight rejection with no invocation or workspace.
   --  Refuse a different journal intent, completed attempt or operation.

   procedure Latest_Execution_Attempt
     (Store          : in out Quality_Manager.Storage.Store;
      Dispatch_Id    : String;
      Attempt_Number : out Positive;
      Operation      : out Quality_Manager.Identities.Operation_Id;
      Result         : out Quality_Manager.Results.Operation_Result);
   --  Resolve the most recently completed durable native attempt.

   procedure Bind_Published_Task
     (Store    : in out Quality_Manager.Storage.Store;
      Dispatch : Quality_Manager.Storage.Schema.Dispatch;
      Result   : out Quality_Manager.Results.Operation_Result);
   --  Perform Bind Published Task.
   --  @param Store Store.
   --  @param Dispatch Dispatch.
   --  @param Result Result.

   procedure Validate_Renewal
     (Store    : in out Quality_Manager.Storage.Store;
      Original : Quality_Manager.Storage.Schema.Dispatch;
      Approval : Quality_Manager.Storage.Schema.Approval;
      Now      : Interfaces.Unsigned_64;
      Result   : out Quality_Manager.Results.Operation_Result);
   --  Recheck the live dispatch and both durable authorizations at admission.

   procedure Publish_Approved
     (Store     : in out Quality_Manager.Storage.Store;
      Planner   : Quality_Manager.Integrations.Improve.Adapter;
      Work      : Quality_Manager.Storage.Schema.Work_Item;
      Approval  : Quality_Manager.Storage.Schema.Approval;
      Now       : Interfaces.Unsigned_64;
      Published : out Quality_Manager.Storage.Schema.Dispatch;
      Result    : out Quality_Manager.Results.Operation_Result);
   --  Perform Publish Approved.
   --  @param Store Store.
   --  @param Planner Planner.
   --  @param Work Work.
   --  @param Approval Approval.
   --  @param Now Now.
   --  @param Published Published.
   --  @param Result Result.

   procedure Execute_Or_Reconcile
     (Store                     : in out Quality_Manager.Storage.Store;
      Runner                    : Quality_Manager.Integrations.Runner.Adapter;
      Operation                 : Quality_Manager.Identities.Operation_Id;
      Dispatch_Id               : String;
      Project_Resource          : String;
      Lease_Owner               : String;
      Expected_Lease_Generation : Interfaces.Unsigned_64;
      New_Lease_Generation      : Interfaces.Unsigned_64;
      Lease_Expires_At          : Interfaces.Unsigned_64;
      Request                   : Quality_Manager.Integrations.Runner.Execution_Request;
      Snapshot                  : out Quality_Manager.Integrations.Runner.Task_Snapshot;
      Result                    : out Quality_Manager.Results.Operation_Result;
      Reserved : access constant Quality_Manager.Storage.Portfolio_Reservation := null;
      Reserved_Work : String := "");
   --  Perform Execute Or Reconcile.
   --  @param Reserved Optional existing portfolio lease group.
   --  @param Reserved_Work Exact durable work identity for that group.
   --  @param Store Store.
   --  @param Runner Runner.
   --  @param Operation Operation.
   --  @param Dispatch_Id Dispatch Id.
   --  @param Project_Resource Project Resource.
   --  @param Lease_Owner Lease Owner.
   --  @param Expected_Lease_Generation Expected Lease Generation.
   --  @param New_Lease_Generation New Lease Generation.
   --  @param Lease_Expires_At Lease Expires At.
   --  @param Request Request.
   --  @param Snapshot Snapshot.
   --  @param Result Result.

   procedure Execute_Persisted
     (Store            : in out Quality_Manager.Storage.Store;
      Runner           : Quality_Manager.Integrations.Runner.Adapter;
      Work_Id          : String;
      Lease_Owner      : String;
      Now              : Interfaces.Unsigned_64;
      Lease_Expires_At : Interfaces.Unsigned_64;
      Timeout_Seconds  : Positive;
      Snapshot         : out Quality_Manager.Integrations.Runner.Task_Snapshot;
      Result           : out Quality_Manager.Results.Operation_Result;
      Maximum_Attempts : Positive := 1;
      Reserved : access constant Quality_Manager.Storage.Portfolio_Reservation := null;
      Prior_Source : access function (Root, Current : String) return String := null;
      Started : access Boolean := null);
   --  Perform Execute Persisted.
   --  @param Prior_Source Native owner projection of the same inspected graph for a queued retry.
   --  @param Started Set immediately before entering native execution or reconciliation.
   --  @param Reserved Optional exact portfolio reservation. Keep its generation through dispatch.
   --  @param Store Store.
   --  @param Runner Runner.
   --  @param Work_Id Work Id.
   --  @param Lease_Owner Lease Owner.
   --  @param Now Now.
   --  @param Lease_Expires_At Lease Expires At.
   --  @param Timeout_Seconds Timeout Seconds.
   --  @param Snapshot Snapshot.
   --  @param Result Result.
   --  @param Maximum_Attempts Maximum durable executions allowed for this dispatch.

   procedure Queue_Persisted
     (Store   : in out Quality_Manager.Storage.Store;
      Runner  : Quality_Manager.Integrations.Runner.Adapter;
      Work_Id : String;
      Result  : out Quality_Manager.Results.Operation_Result);
   --  Perform Queue Persisted.
   --  @param Store Store.
   --  @param Runner Runner.
   --  @param Work_Id Work Id.
   --  @param Result Result.

   procedure Integrate_Qualified
     (Store : in out Quality_Manager.Storage.Store; Runner : Quality_Manager.Integrations.Runner.Adapter;
      Context : Quality_Manager.Integration_Contexts.Context; Now : Interfaces.Unsigned_64;
      Outcome : out Quality_Manager.Integrations.Runner.Qualified_Outcome;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Journal exact independently qualified integration, invoke native authority outside the database, and reconcile.
   --  @param Store Writable coordinator store with complete candidate and qualification evidence.
   --  @param Runner Existing native execution adapter; qualified capability is mandatory, with no legacy fallback.
   --  @param Context Trusted complete owner-adapter evidence and exact operator grants.
   --  @param Now Caller clock; every fresh admission also checks the producer clock.
   --  @param Outcome Exact immutable native outcome; unavailable verification never becomes remediation success.
   --  @param Result Successful application still requires independent registered-source assessment and verification.
   --  An attached process fence that can reenter this store is refused before yielding its handle. Such callers
   --  require an independent cancellation monitor; this operation never silently disables their fence.

   procedure Recover_Qualified
     (Store : in out Quality_Manager.Storage.Store; Runner : Quality_Manager.Integrations.Runner.Adapter;
      Context : Quality_Manager.Recovery_Contexts.Context; Now : Interfaces.Unsigned_64;
      Outcome : out Quality_Manager.Integrations.Runner.Recovery_Outcome;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Journal, invoke and reconcile separately authorized native recovery without changing failed verification.
   --  @param Store Writable coordinator store with exact original integration and independent failed verification.
   --  @param Runner Existing native execution adapter with the explicit qualified recovery capability.
   --  @param Context Trusted complete recovery evidence and separate operator approval.
   --  @param Now Caller clock; every fresh admission independently checks current producer time.
   --  @param Outcome Exact immutable native restoration result; never a successful remediation.
   --  @param Result Restoration succeeds only for the original baseline; negative terminal outcomes remain negative.
   --  Reentrant process fences are refused before database handoff, as for qualified integration.

   procedure Integrate_Persisted
     (Store            : in out Quality_Manager.Storage.Store;
      Runner           : Quality_Manager.Integrations.Runner.Adapter;
      Work_Id          : String;
      Lease_Owner      : String;
      Now              : Interfaces.Unsigned_64;
      Lease_Expires_At : Interfaces.Unsigned_64;
      Snapshot         : out Quality_Manager.Integrations.Runner.Task_Snapshot;
      Result           : out Quality_Manager.Results.Operation_Result);
   --  Perform Integrate Persisted.
   --  @param Store Store.
   --  @param Runner Runner.
   --  @param Work_Id Work Id.
   --  @param Lease_Owner Lease Owner.
   --  @param Now Now.
   --  @param Lease_Expires_At Lease Expires At.
   --  @param Snapshot Snapshot.
   --  @param Result Result.

   procedure Integrate_Or_Reconcile
     (Store                     : in out Quality_Manager.Storage.Store;
      Runner                    : Quality_Manager.Integrations.Runner.Adapter;
      Journal_Operation         : Quality_Manager.Identities.Operation_Id;
      Project_Resource          : String;
      Lease_Owner               : String;
      Expected_Lease_Generation : Interfaces.Unsigned_64;
      New_Lease_Generation      : Interfaces.Unsigned_64;
      Lease_Expires_At          : Interfaces.Unsigned_64;
      Request                   : Quality_Manager.Integrations.Runner.Execution_Request;
      Snapshot                  : out Quality_Manager.Integrations.Runner.Task_Snapshot;
      Result                    : out Quality_Manager.Results.Operation_Result);
   --  Perform Integrate Or Reconcile.
   --  @param Store Store.
   --  @param Runner Runner.
   --  @param Journal_Operation Journal Operation.
   --  @param Project_Resource Project Resource.
   --  @param Lease_Owner Lease Owner.
   --  @param Expected_Lease_Generation Expected Lease Generation.
   --  @param New_Lease_Generation New Lease Generation.
   --  @param Lease_Expires_At Lease Expires At.
   --  @param Request Request.
   --  @param Snapshot Snapshot.
   --  @param Result Result.
end Quality_Manager.Dispatch;
