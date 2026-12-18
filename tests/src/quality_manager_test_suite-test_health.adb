with Quality_Manager.Health.Heartbeats;
with Quality_Manager.Storage.Inbox;
with GNAT.OS_Lib;
with Hostkit.Process;
with Hostkit.Host;
with Quality_Manager.Health.Supervisor;
with Quality_Manager.Health;

separate (Quality_Manager_Test_Suite)
procedure Test_Health (Item : in out Fixture) is
   pragma Unreferenced (Item);
   use Quality_Manager.Health;
   package R renames Quality_Manager.Results;
   Policy : Quality_Manager.Config.Production_Options;
   Id : constant Unbounded_String := To_Unbounded_String (String'[1 .. 64 => 'a']);
   Value : Snapshot :=
     (1, To_Unbounded_String ("deployment"), To_Unbounded_String ("store"), [others => (Available, 100, Id)]);
   function Check (Now : Seconds := 110) return Report is (Evaluate (Policy, "store", Now, Value));
   Outcome : Report;
begin
   Assert (Check.Result.Kind = R.Invalid_Request, "unvalidated policy");
   Policy.Validated := True;
   Policy.Deployment_Identity := Value.Deployment;
   Value.Version := 2;
   Assert (Check.Result.Kind = R.Incompatible_Contract, "version");
   Value.Version := 1;
   Value.Store_Id := To_Unbounded_String ("other");
   Assert (Check.Result.Kind = R.Integrity_Error and then not Check.Mutation, "store replacement");
   Value.Store_Id := To_Unbounded_String ("store");
   Assert (Check (99).Result.Kind = R.Invalid_Request, "future evidence");
   Value.Checks (Backup).Evidence := Null_Unbounded_String;
   Assert (Check.Result.Kind = R.Invalid_Request, "missing evidence");
   Value.Checks (Backup).Evidence := Id;
   Assert (Check (159).Status = Healthy and then Check.Mutation, "valid health");
   Assert (Check (160).Status = Unsafe and then not Check (160).Independent_Assessment, "expiry boundary");
   for Part in Component loop
      Value.Checks (Part).State := Failed;
      Outcome := Check;
      Assert (Outcome.Result.Kind = R.Success and then not Outcome.Mutation and then Outcome.Faults (Part)
              and then Outcome.Independent_Assessment = (Part /= Assessment), Part'Image);
      Value.Checks (Part).State := Available;
   end loop;
   Value.Checks (Model).State := Failed;
   Assert (Check.Status = Degraded and then Check.Independent_Assessment, "model outage");
   Value.Checks (Coordinator).State := Unknown;
   Assert (Check.Status = Unavailable, "coordinator unknown");
   Value.Checks (State_Integrity).State := Failed;
   Assert (Check.Status = Unsafe and then not Check.Mutation, "integrity takes precedence");
   declare
      use Quality_Manager.Health.Supervisor;
      package OS renames GNAT.OS_Lib;
      use type OS.Process_Id;
      Root_Path : constant String := "/tmp/qm-pulse-test";
      function Prepare return String is
      begin
         if Ada.Directories.Exists (Root_Path) then Ada.Directories.Delete_Tree (Root_Path); end if;
         Ada.Directories.Create_Directory (Root_Path);
         return Root_Path;
      end Prepare;
      Args : OS.Argument_List := [new String'("pulse"), new String'(Prepare)];
      Child : constant OS.Process_Id := OS.Non_Blocking_Spawn ("./bin/qm_adapter_fixture", Args);
      PID : constant Integer := OS.Pid_To_Integer (Child);
      Other : OS.Process_Id;
      Done : Boolean;
      Registration_Of_Child : constant Registration :=
        (1, Value.Deployment, Value.Store_Id, To_Unbounded_String (Hostkit.Process.Identity_Of (PID)), PID);
      Expected : Registration := Registration_Of_Child;
      Now : constant Seconds := Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
      Beat : Pulse := (Expected, Now);
      function Probe return Observation is (Inspect (Policy, "store", Expected, Beat));
   begin
      OS.Free (Args (1));
      OS.Free (Args (2));
      declare
         package H renames Quality_Manager.Health.Heartbeats;
         Token : constant String (1 .. 32) := [others => 'b'];
         Pin : constant String := To_String (Id);
         Status : R.Operation_Result;
         function Read_Pulse (Key : String := Token; Binding : String := Pin) return Observation is
           (H.Observe (Root_Path, Key, Binding, "store", Policy, Expected));
      begin
         for Attempt in 1 .. 100 loop
            exit when Ada.Directories.Exists (Root_Path & "/coordinator.pulse");
            delay 0.01;
         end loop;
         Assert (Read_Pulse.Diagnosis = Responsive, "independent process heartbeat");
         Assert (Read_Pulse ([1 .. 32 => 'c']).Result.Kind = R.Integrity_Error, "prior invocation");
         Assert (Read_Pulse (Token, [1 .. 64 => 'c']).Result.Kind = R.Integrity_Error, "wrong binding");
         Assert (Read_Pulse ("").Result.Kind = R.Integrity_Error, "missing invocation");
         H.Publish (Root_Path, "", "deployment", "store", Pin, Status);
         Assert (Status.Kind = R.Invalid_Request, "invalid publication");
         H.Publish (Root_Path, Token, "deployment", "store", Pin, Status);
         Assert (Status.Kind = R.Success and then Read_Pulse.Result.Kind = R.Integrity_Error, "replaced process");
         Ada.Directories.Delete_Tree (Root_Path);
         Assert (Read_Pulse.Result.Kind = R.Integrity_Error, "missing pulse");
      end;
      Assert (Probe.Diagnosis = Responsive and then Probe.Check.State = Available, "live child");
      Beat.At_Time := Now - 60;
      Assert (Probe.Diagnosis = Stalled, "stale heartbeat");
      Beat.At_Time := Now + 300;
      Assert (Probe.Result.Kind = R.Invalid_Request, "future heartbeat");
      Beat.At_Time := Now;
      Expected.Instance := To_Unbounded_String ("prior-process");
      Assert (Probe.Result.Kind = R.Integrity_Error, "substituted heartbeat");
      Beat.Source := Expected;
      Assert (Probe.Diagnosis = Replaced, "PID reuse");
      Expected.PID := Hostkit.Host.Own_Process_Id;
      Assert (Probe.Result.Kind = R.Invalid_Request, "self-supervision");
      Expected.Version := 2;
      Assert (Probe.Result.Kind = R.Incompatible_Contract, "unsupported registration");
      Expected := Registration_Of_Child;
      Beat.Source := Expected;
      OS.Wait_Process (Other, Done);
      Assert (Done and then Child = Other and then Probe.Diagnosis = Gone and then Probe.Check.State = Failed,
              "fresh heartbeat cannot mask a stopped process");
      declare
         package B renames Quality_Manager.Storage.Inbox;
         package S renames Quality_Manager.Storage;
         package Q renames Quality_Manager.Scheduler;
         Root : constant String := "/tmp/qm-test-independent-supervision";
         DB : aliased S.Store;
         Alerts : S.Store;
         Queue : Q.Scheduler_Type;
         Status : R.Operation_Result;
         Ids : B.Identifiers.Vector;
         Incident : B.Message;
         Current : Snapshot := Value;
         Assessment_View : Report;
         Sample : constant Observation := Probe;
      begin
         if Ada.Directories.Exists (Root) then Ada.Directories.Delete_Tree (Root); end if;
         Ada.Directories.Create_Directory (Root);
         S.Open (DB, Root & "/coordinator.db", True, Status);
         Assert (Status.Kind = R.Success, "supervision fixture");
         S.Open (Alerts, Root & "/alerts.db", True, Status);
         Assert (Status.Kind = R.Success, "alert store");
         Q.Initialize (Queue);
         Q.Configure (Queue, DB'Unchecked_Access);
         Q.Require_Capacity (Queue);
         Current.Store_Id := To_Unbounded_String (S.Identity (DB));
         Expected.Store_Id := Current.Store_Id;
         Beat.Source := Expected;
         Current.Checks := [others => (Available, Sample.Check.Observed, Id)];
         Current.Checks (Coordinator) := Inspect (Policy, S.Identity (DB), Expected, Beat).Check;
         Assert (Current.Checks (Coordinator).State = Failed, "independent failure evidence");
         Q.Apply_Health (Queue, Alerts, Policy, Current, Assessment_View, Status);
         Assert (Status.Kind = R.Success and then Assessment_View.Status = Unavailable
                 and then Assessment_View.Independent_Assessment and then Q.Is_Stopping (Queue), "failed supervisor");
         S.Close (Alerts, Status);
         S.Open (Alerts, Root & "/alerts.db", True, Status, Require_Existing => True);
         Q.Apply_Health (Queue, Alerts, Policy, Current, Assessment_View, Status);
         Assert (Status.Kind = R.Success, "replay incident");
         B.Pending (Alerts, Ids, 2, Status);
         Assert (Status.Kind = R.Success and then Natural (Ids.Length) = 1, "incident lost or duplicated");
         B.Inspect (Alerts, Ids.First_Element, Incident, Status);
         Assert (Status.Kind = R.Success and then Index (Incident.Evidence, "COORDINATOR=") > 0,
                 "missing independent failure evidence");
         Current.Checks (State_Integrity).State := Failed;
         Q.Apply_Health (Queue, Alerts, Policy, Current, Assessment_View, Status);
         Assert (Status.Kind = R.Success and then Assessment_View.Status = Unsafe, "unsafe transition");
         B.Pending (Alerts, Ids, 2, Status);
         Assert (Status.Kind = R.Success and then Natural (Ids.Length) = 2, "integrity transition lost");
         Q.Shutdown (Queue);
         S.Close (DB, Status);
         S.Close (Alerts, Status);
      end;
   end;
end Test_Health;
