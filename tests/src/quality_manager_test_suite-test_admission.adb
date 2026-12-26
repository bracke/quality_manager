with Quality_Manager.Health;
with Quality_Manager.Storage.Inbox;
with Quality_Manager.Resource_Commands;
with Quality_Manager.Resources.Estimates;

separate (Quality_Manager_Test_Suite)
procedure Test_Admission (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package S renames Quality_Manager.Storage;
   package Q renames Quality_Manager.Scheduler;
   package R renames Quality_Manager.Results;
   package C renames Quality_Manager.Resources.Estimates;
   Root : constant String := "/tmp/qm-test-admission";
   Owner : constant String (1 .. 64) := [others => 'a'];
   DB : aliased S.Store;
   Queue, Other : Q.Scheduler_Type;
   First, Second, Empty : Q.Admission;
   Status : R.Operation_Result;
   Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
   Work_Id : Unbounded_String;
   Resource : Q.Work_Resource;
   Found : Boolean;
   Mode : Natural := 0;
   Reply : Unbounded_String;
   Args : Quality_Manager.CLI.Argument_Vectors.Vector;
   procedure Explain (Work, Expected : String) is
   begin
      S.Explain_Capacity (DB, Q.Job_Key (Work, "project:" & Work, Q.Assessment_Resource), Reply, Status);
      Assert (Status.Kind = R.Success and then Index (Reply, Expected) /= 0, "decision " & To_String (Reply));
   end Explain;
   procedure Resolve
     (Work, Project : String; Kind : Q.Work_Resource; Request : out S.Capacity_Request;
      Status : out R.Operation_Result) is
   begin
      if (Project /= "project:" & Work and then Project /= "quality-project:fixture:1")
        or else Kind /= Q.Assessment_Resource or else Mode = 3 then
         raise Program_Error;
      end if;
      if Mode = 5 then Q.Request_Stop (Queue); end if;
      Request := (others => <>);
      Request.Root := To_Unbounded_String (Root);
      Request.Policy.Validated := True;
      Request.Policy.Resource_Sampling_Seconds := 300;
      Request.Scratch := (True, 1);
      Request.Observation :=
        (Version => 1, Root => Request.Root, Observed => Now, Memory => (True, 12_288 * 1_048_576),
         Disk => (True, 20_000 * 1_048_576), CPU_Percent => (True, 0), Processors => (True, 8), others => <>);
      if Mode = 0 and then Work = "a" then Request.Observation.Memory := (False, 0);
      elsif Mode = 1 then Request.Work := C.Agent;
      elsif Mode = 2 then Request.Observation.Memory.Value := 6_144 * 1_048_576;
      end if;
      Status := R.Make_Result (R.Success);
   end Resolve;
   Confirmed : Boolean := False;
   Deadline : Interfaces.Unsigned_64 := Now + 300;
   function Stopped (Coordinator, Job, Worker : String; Deadline, Generation : Interfaces.Unsigned_64)
                     return Boolean is
     (Coordinator = S.Identity (DB) and then Job'Length = 64 and then Worker = Owner and then
        Deadline > Now and then Generation > 0 and then Confirmed);
   procedure Recover (Fence : Interfaces.Unsigned_64; Expected : R.Result_Kind) is
   begin
      Q.Recover_Admission (Queue, "work:deferred", "quality-project:fixture:1", Q.Assessment_Resource,
                           Owner, Deadline, Fence, Stopped'Access, Status);
      Assert (Status.Kind = Expected, "restart reconciliation " & R.Message (Status));
   end Recover;
   procedure Take (Value : out Q.Admission) is
   begin
      Q.Admit (Queue, Owner, Deadline, Resolve'Access, Value, Status);
   end Take;
begin
   if Ada.Directories.Exists (Root) then Ada.Directories.Delete_Tree (Root); end if;
   Ada.Directories.Create_Directory (Root);
   S.Open (DB, Root & "/store.db", True, Status);
   Assert (Status.Kind = R.Success, "open");
   Q.Initialize (Queue);
   Q.Configure (Queue, DB'Unchecked_Access, 2, 1);
   Take (Empty);
   Assert (Status.Kind = R.Invalid_Request, "unbounded queue");
   Q.Require_Capacity (Queue);
   for Ch in Character range 'a' .. 'c' loop
      Q.Enqueue_Work (Queue, [1 => Ch], "project:" & Ch, Quality_Manager.Priorities.Campaign_Work,
                      1, Q.Assessment_Resource);
   end loop;
   Q.Take_Next (Queue, Work_Id, Resource, Found);
   Assert (not Found, "unreserved selection");
   Take (First);
   Assert (Status.Kind = R.Success and then Q.Work_Id (First) = "b"
           and then Q.Kind_Of (First) = Q.Assessment_Resource, "skip unknown demand");
   Explain ("a", "unknown resource");
   Explain ("b", """active""");
   S.Explain_Capacity (DB, Q.Job_Key ("b", "other", Q.Assessment_Resource), Reply, Status);
   Assert (Status.Kind = R.Not_Found and then Length (Reply) = 0, "wrong project decision");
   Q.Complete (Queue, "b");
   Q.Defer_Work (Queue, "b");
   Assert (Q.Active_Count (Queue, Q.Assessment_Resource) = 1, "bypass release");
   Mode := 1;
   Take (Empty);
   Assert (Status.Kind = R.Integrity_Error and then Q.Pending_Count (Queue) = 2, "wrong class");
   Mode := 3;
   Take (Empty);
   Assert (Status.Kind = R.Execution_Error and then Q.Pending_Count (Queue) = 2, "resolver failure");
   Mode := 2;
   Take (Empty);
   Assert (Status.Kind = R.Resource_Limit and then Q.Work_Id (Empty) = "", "capacity lowers worker count");
   Explain ("a", "outstanding reservations");
   Explain ("a", "requested memory_bytes=");
   Explain ("a", "remaining memory_bytes=");
   Explain ("a", "disk_bytes=");
   Explain ("a", "cpu_cores=");
   Explain ("a", "held_by=" & Q.Job_Key ("b", "project:b", Q.Assessment_Resource));
   Explain ("a", "expires_unix=");
   Mode := 5;
   Take (Empty);
   Assert (Status.Kind = R.Interrupted and then Q.Pending_Count (Queue) = 2, "stop during selection");
   Q.Resume (Queue);
   Mode := 4;
   Take (Second);
   Assert (Status.Kind = R.Success and then Q.Work_Id (Second) = "a", "restored priority");
   Take (Empty);
   Assert (Status.Kind = R.Not_Ready and then Q.Pending_Count (Queue) = 1, "worker ceiling");
   Q.Finish (Other, First, Status);
   Assert (Status.Kind = R.Integrity_Error, "foreign queue");
   Q.Finish (Queue, First, Status);
   Assert (Status.Kind = R.Success, "release first");
   Explain ("b", """released""");
   Q.Finish (Queue, Second, Status);
   Assert (Status.Kind = R.Success and then Q.Active_Count (Queue, Q.Assessment_Resource) = 0, "release second");
   declare
      package H renames Quality_Manager.Health;
      package B renames S.Inbox;
      Alerts : S.Store;
      Ids : B.Identifiers.Vector;
      Policy : Quality_Manager.Config.Production_Options;
      Observation : H.Snapshot :=
        (1, To_Unbounded_String ("deployment"), To_Unbounded_String (S.Identity (DB)),
         [others => (H.Available, Now, To_Unbounded_String (Owner))]);
      View : H.Report;
   begin
      Policy.Validated := True;
      Policy.Deployment_Identity := Observation.Deployment;
      S.Open (Alerts, Root & "/supervisor.db", True, Status);
      Assert (Status.Kind = R.Success, "supervisor inbox");
      Q.Apply_Health (Queue, Alerts, Policy, Observation, View, Status);
      Assert (Status.Kind = R.Success and then not Q.Is_Stopping (Queue), "healthy admission");
      Observation.Checks (H.Model).State := H.Failed;
      Q.Apply_Health (Queue, Alerts, Policy, Observation, View, Status);
      Assert (Status.Kind = R.Success and then View.Independent_Assessment and then Q.Is_Stopping (Queue),
              "model fault permits independent assessment only");
      Observation.Checks (H.State_Integrity).State := H.Failed;
      for Replay in 1 .. 2 loop
         Q.Apply_Health (Queue, Alerts, Policy, Observation, View, Status);
         Assert (Status.Kind = R.Success and then not View.Mutation, "integrity incident");
      end loop;
      Q.Resume (Queue);
      Take (Empty);
      Assert (Status.Kind = R.Not_Ready and then Q.Is_Stopping (Queue), "manual resume bypassed health latch");
      Observation.Checks (H.Model).State := H.Available;
      Observation.Checks (H.State_Integrity).State := H.Available;
      Q.Apply_Health (Queue, Alerts, Policy, Observation, View, Status);
      Assert (Status.Kind = R.Stale_Evidence and then not View.Mutation, "pre-failure readings");
      S.Close (Alerts, Status);
      Q.Apply_Health (Queue, Alerts, Policy, Observation, View, Status);
      Assert (Status.Kind = R.Integrity_Error and then Q.Is_Stopping (Queue), "inbox unavailable");
      S.Open (Alerts, Root & "/supervisor.db", False, Status);
      B.Pending (Alerts, Ids, 8, Status);
      Assert (Status.Kind = R.Success and then Natural (Ids.Length) = 2, "durable deduplicated incidents");
      S.Close (Alerts, Status);
      B.Pending (DB, Ids, 8, Status);
      Assert (Status.Kind = R.Success and then Ids.Is_Empty, "incident written into suspect state");
   end;
   Q.Shutdown (Queue);
   S.Put (DB, (Kind => S.Work_Item_Record, Entity_Key => To_Unbounded_String ("work:deferred"),
               State => To_Unbounded_String ("QUEUED"), Generation => 1,
               Payload => To_Unbounded_String
                 ("{""quality_database_id"":""fixture"",""quality_project_id"":1,""task"":""__assessment__""}"),
               others => <>), Status);
   Assert (Status.Kind = R.Success, "seed deferred work");
   Q.Initialize (Queue);
   Q.Configure (Queue, DB'Unchecked_Access);
   Q.Require_Capacity (Queue);
   Q.Reconcile (Queue);
   Take (First);
   Assert (Status.Kind = R.Success and then Q.Generation (First) = 1, "initial claim");
   Q.Shutdown (Queue);
   S.Close (DB, Status);
   S.Open (DB, Root & "/store.db", True, Status);
   Assert (Status.Kind = R.Success, "restart");
   Q.Initialize (Queue);
   Q.Configure (Queue, DB'Unchecked_Access);
   Q.Require_Capacity (Queue);
   Q.Reconcile (Queue);
   Take (Empty);
   Assert (Status.Kind = R.Stale_Evidence and then Q.Work_Id (Empty) = "", "duplicate dispatch on restart");
   Recover (1, R.Invalid_Request);
   Q.Request_Stop (Queue);
   Recover (1, R.Not_Ready);
   Confirmed := True;
   Recover (2, R.Stale_Evidence);
   Recover (1, R.Success);
   Recover (1, R.Success);
   Assert (Q.Pending_Count (Queue) = 1, "repeated reconciliation duplicated work");
   Q.Resume (Queue);
   Deadline := Deadline + 1;
   Take (Second);
   Assert (Status.Kind = R.Success and then Q.Generation (Second) = 2, "fenced redispatch");
   Q.Request_Stop (Queue);
   S.Transition_Work (DB, "work:deferred", Quality_Manager.Model.Queued, Quality_Manager.Model.Cancelled,
                      "event:cancel", "confirmed cancellation", "test receipt", Status);
   Assert (Status.Kind = R.Success, "durable cancellation");
   Recover (2, R.Success);
   Q.Resume (Queue);
   Q.Reconcile (Queue);
   Assert (Q.Pending_Count (Queue) = 0 and then Q.Active_Count (Queue, Q.Assessment_Resource) = 0,
           "cancelled work returned to queue");
   Q.Shutdown (Queue);
   S.Close (DB, Status);
   Args.Append ("resources");
   Args.Append ("--help");
   Quality_Manager.Resource_Commands.Run (Args, Reply, Status);
   Assert (Status.Kind = R.Success and then Index (Reply, "--work") > 0, "help");
   Args.Replace_Element (2, "show");
   Quality_Manager.Resource_Commands.Run (Args, Reply, Status);
   Assert (Status.Kind = R.Invalid_Request, "missing lookup fields");
   Args.Append ("--database");
   Args.Append (Root & "/store.db");
   Args.Append ("--work");
   Args.Append ("work:deferred");
   Args.Append ("--project");
   Args.Append ("quality-project:fixture:1");
   Args.Append ("--kind");
   Args.Append ("unknown");
   Quality_Manager.Resource_Commands.Run (Args, Reply, Status);
   Assert (Status.Kind = R.Invalid_Request, "unknown class");
   Args.Replace_Element (10, "assessment");
   Quality_Manager.Resource_Commands.Run (Args, Reply, Status);
   Assert (Status.Kind = R.Success and then Index (Reply, """released""") > 0, "post-restart command");
end Test_Admission;
