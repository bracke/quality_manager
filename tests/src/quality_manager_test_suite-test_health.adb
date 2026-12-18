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
   Id : constant Unbounded_String := To_Unbounded_String (String'(1 .. 64 => 'a'));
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
      Args : OS.Argument_List := [new String'("2")];
      Child : constant OS.Process_Id := OS.Non_Blocking_Spawn ("/usr/bin/sleep", Args);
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
   end;
end Test_Health;
