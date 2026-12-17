with Quality_Manager.Dispatch;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Source_Bindings;
with Quality_Manager.Storage.Portfolio.Scheduling;
with Quality_Manager.Scheduler;
with Quality_Manager.Priorities;

separate (State_Snapshot_Contract_Tests)
procedure Check_Scheduling (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package G renames C.Portfolio;
   package Jobs renames G.Scheduling;
   package Sch renames Quality_Manager.Scheduler;
   package P renames Quality_Manager.Priorities;
   use type Interfaces.Unsigned_64;
   use type G.Algorithms.Keys.Set;
   function U (Value : String) return Unbounded_String renames To_Unbounded_String;
   function S (Value : Unbounded_String) return String renames To_String;
   procedure Write (Path, Content : String) renames Project_Tools.Files.Write_Raw_File;
   Root : constant String := T.Fresh_Temp_Dir ("portfolio-jobs");
   LF : constant Character := ASCII.LF;
   Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
   Paths, Identities : Texts;
   DB : C.Store;
   Registry : A.Store;
   Queue : Sch.Scheduler_Type;
   Status : R.Operation_Result;
   Head : G.Graph;
   Held, Old : Jobs.Reservation;
   Other : aliased Jobs.Reservation;
   Kind : Sch.Work_Resource;
   Lib, App, Independent : Quality_Manager.Identities.Project_Key;
   Expiry : constant Interfaces.Unsigned_64 := Now + 900;

   procedure Register (Name : String; Key : out Quality_Manager.Identities.Project_Key) is
      Path : constant String := Root & "/" & Name;
      Manifest : constant String := "name = """ & Name & """" & LF & "version = ""1.0.0""" & LF;
      Lock : constant String := "[solution]" & LF & "[solution.context]" & LF & "solved = true" & LF;
   begin
      Ada.Directories.Create_Path (Path & "/alire");
      Write (Path & "/alire.toml", Manifest &
               (if Name = "app" then "[[depends-on]]" & LF & "lib = ""*""" & LF
                & "[[pins]]" & LF & "lib = { path = ""../lib"" }" & LF else ""));
      Write (Path & "/alire/alire.lock", Lock &
               (if Name = "app" then "[[solution.state]]" & LF & "crate = ""lib""" & LF
                & "transitivity = ""direct""" & LF & "versions = ""*""" & LF & "fulfilment = ""linked""" & LF
                & "[solution.state.link]" & LF & "path = ""../lib""" & LF else ""));
      Key := (Identities (Assessment), Ada_Quality.Storage.Registry.Add_Project (Registry, Path), U (Path));
   end Register;

   procedure Add (Name : String; Key : Quality_Manager.Identities.Project_Key; Class : P.Priority_Class) is
      Work : constant C.Schema.Work_Item :=
        (Work_Id => U (Name), Global_Remediation => U ("rem:" & Name), Project => Key,
         Origin => Quality_Manager.Model.Maintenance, Finding_Identities => U ("finding"), Priority => 1,
         Baseline_Assessment_Run => 1, Improve_Plan_Id => U ("PLAN-001"), Improve_Revision => 1,
         Improve_Task_Id => U (Name), Improve_Content_SHA256 => U ("content"),
         Planned_Source_Fingerprint => U ("source"),
         Owner_Source_Binding => U (Quality_Manager.Source_Bindings.Encode
           ((U ("source"), U ("working"), U ("native-fixture-source"), U ("project-identity"),
             U ("policy-fingerprint")))),
         Effective_Policy_Digest => U ("policy"), State => Quality_Manager.Model.Queued, others => <>);
   begin
      C.Records.Save (DB, Work, Status);
      Assert (Status.Kind = R.Success, "queue " & R.Message (Status));
      if Name = "work:independent" then
         declare
            Mapping : constant C.Schema.Dispatch :=
              (Dispatch_Id => U ("dispatch:independent"), Work_Id => Work.Work_Id,
               Logical_Remediation => Work.Global_Remediation,
               Improve_Task => (Work.Improve_Plan_Id, 1, Work.Improve_Task_Id),
               Native_Task_Id => U ("TASK-001"), Authorization_Id => U ("approval"),
               State => Quality_Manager.Model.Published, Active => True);
         begin
            C.Records.Save (DB, Mapping, Status);
            Assert (Status.Kind = R.Success, "dispatch mapping");
         end;
      end if;
      Sch.Enqueue_Work (Queue, Name, Jobs.Resource (Key), Class, 1, Sch.Agent_Resource);
   end Add;

   procedure Take (Value : out Jobs.Reservation; Gen : Positive := 1) is
   begin
      Jobs.Take_Next (DB, Queue, Gen, S (Paths (Assessment)), "worker", Expiry, Kind, Value, Status);
   end Take;

   procedure Finish (Value : in out Jobs.Reservation) is
      Name : constant String := Jobs.Work_Id (Value);
   begin
      Jobs.Release (DB, Value, Status);
      Assert (Status.Kind = R.Success, "release " & R.Message (Status));
      Sch.Complete (Queue, Name);
   end Finish;

   procedure Race is
      task type Worker is
         entry Outcome (Value : out Jobs.Reservation);
      end Worker;
      task body Worker is
         Value : Jobs.Reservation;
         Reply : R.Operation_Result;
         Slot : Sch.Work_Resource;
      begin
         Jobs.Take_Next (DB, Queue, 1, S (Paths (Assessment)), "racer", Expiry, Slot, Value, Reply);
         accept Outcome (Value : out Jobs.Reservation) do
            Value := Worker.Value;
         end Outcome;
      end Worker;
      Left, Right : Worker;
   begin
      Left.Outcome (Held);
      Right.Outcome (Other);
      Assert ((Jobs.Fence (Held) = 0) xor (Jobs.Fence (Other) = 0), "overlap admitted or both lost");
      if Jobs.Fence (Held) = 0 then Held := Other; end if;
      Finish (Held);
   end Race;
begin
   Create (Root, Paths, Identities);
   A.Open (Registry, S (Paths (Assessment)));
   Register ("lib", Lib);
   Register ("app", App);
   Register ("independent", Independent);
   A.Close (Registry);
   C.Open (DB, S (Paths (Coordinator)), True, Status);
   Assert (Status.Kind = R.Success, "open scheduler store");
   Head := G.Capture (DB, 1, S (Paths (Assessment)), S (Identities (Assessment)));
   Assert (Jobs.Resources (Head, Lib) = [Jobs.Resource (Lib), Jobs.Resource (App)]
           and then Jobs.Resources (Head, App) = Jobs.Resources (Head, Lib), "incomplete closure");
   Sch.Initialize (Queue);
   Sch.Configure (Queue, null, Agent_Workers => 3);
   Add ("work:app", App, P.Release_Blocker);
   Add ("work:independent", Independent, P.Campaign_Work);
   Add ("work:lib", Lib, P.Critical_Regression);
   Take (Held);
   Assert (Status.Kind = R.Success and then Jobs.Work_Id (Held) = "work:lib", "priority " & R.Message (Status));
   C.Check_Reservation (DB, Held, "work:lib", Jobs.Resource (Lib), "worker", Jobs.Fence (Held), Expiry, Status);
   Assert (Status.Kind = R.Success, "missing execution reservation");
   C.Check_Reservation (DB, Held, "work:app", Jobs.Resource (Lib), "worker", Jobs.Fence (Held), Expiry, Status);
   Assert (Status.Kind = R.Authorization_Required, "wrong work reused reservation");
   C.Check_Reservation (DB, Held, "work:lib", Jobs.Resource (Lib), "worker", Jobs.Fence (Held), Expiry + 1, Status);
   Assert (Status.Kind /= R.Success, "extended reservation");
   Old := Held;
   C.Close (DB, Status);
   C.Open (DB, S (Paths (Coordinator)), True, Status);
   Take (Other);
   Assert (Status.Kind = R.Success and then Jobs.Work_Id (Other) = "work:independent", "blocked disjoint work");
   declare
      package Runner renames Quality_Manager.Integrations.Runner;
      Native : Runner.Adapter;
      Snapshot : Runner.Task_Snapshot;
      Path : constant String := Ada.Directories.Containing_Directory (Ada.Command_Line.Command_Name);
   begin
      Runner.Initialize (Native, Path & "/qm_adapter_fixture");
      Quality_Manager.Dispatch.Execute_Persisted
        (DB, Native, "work:independent", "worker", Now, Expiry, 60, Snapshot, Status, Reserved => Other'Access);
      Assert (Status.Kind = R.Success, "portfolio dispatch " & R.Message (Status));
      C.Check_Reservation (DB, Other, "work:independent", Jobs.Resource (Independent), "worker",
                           Jobs.Fence (Other), Expiry, Status);
      Assert (Status.Kind = R.Success, "dispatch replaced the project fence");
   end;
   Finish (Other);
   Take (Other);
   Assert (Status.Kind = R.Not_Ready and then Sch.Pending_Count (Queue) = 1, "overlap lost after restart");
   Finish (Held);
   Take (Other);
   Assert (Status.Kind = R.Success and then Jobs.Fence (Other) > 1, "pending retry");
   Jobs.Release (DB, Old, Status);
   Assert (Status.Kind /= R.Success, "stale release");
   Finish (Other);
   Sch.Enqueue_Work (Queue, "work:app", Jobs.Resource (App), P.Release_Blocker, 1, Sch.Agent_Resource);
   Sch.Enqueue_Work (Queue, "work:lib", Jobs.Resource (Lib), P.Release_Blocker, 1, Sch.Agent_Resource);
   Race;
   Head := G.Capture (DB, 2, S (Paths (Assessment)), S (Identities (Assessment)));
   Take (Held);
   Assert (Status.Kind = R.Stale_Evidence and then Sch.Pending_Count (Queue) = 1, "accepted superseded graph");
   Take (Held, Head.Generation);
   Assert (Status.Kind = R.Success, "retry under current graph");
   Finish (Held);
   Sch.Shutdown (Queue);
   C.Close (DB, Status);
   Ada.Directories.Delete_Tree (Root);
end Check_Scheduling;
