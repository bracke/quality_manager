with Quality_Manager.Resources.Native;
with Quality_Manager.Resources.Estimates;

separate (QM_Native_Workflow_Tests)
procedure Check_Capacity (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package R renames Quality_Manager.Resources;
   package Q renames Quality_Manager.Results;
   package C renames R.Estimates;
   use type Q.Result_Kind;
   use type R.Amount;
   Root : constant String := To_String (Sandbox);
   Id : constant String := GNAT.SHA256.Digest ("capacity fixture");
   Policy : Quality_Manager.Config.Production_Options;
   MiB : constant R.Amount := 1_048_576;
   Value : R.Snapshot;
   Result : Q.Operation_Result;
   function Check
     (Work : C.Work_Class := C.Assessment; Now : R.Amount := 110; Model : String := "";
      Disk : R.Measurement := (True, 1); Workers : Positive := 1) return C.Estimate is
     (C.Evaluate (Policy, Value, Root, Model, Now, Work, Disk, Workers));
begin
   R.Native.Sample (Root, 3_601, Value, Result);
   Assert (Result.Kind = Q.Invalid_Request, "unbounded interval");
   R.Native.Sample (Root, 1, Value, Result);
   Assert (Result.Kind = Q.Success and then Value.CPU_Percent.Known and then Value.CPU_Percent.Value <= 100,
           "Linux affinity sampling");
   Value := (Version => 1, Root => To_Unbounded_String (Root), Observed => 100,
             Memory => (True, 6_144 * MiB), Disk => (True, 10_240 * MiB + 1),
             Processors => (True, 4), CPU_Percent => (True, 60), others => <>);
   Assert (Check.Result.Kind = Q.Invalid_Request, "unvalidated policy");
   Policy.Validated := True;
   Assert (Check.Result.Kind = Q.Success and then Check.Available.CPU = 1, "inclusive policy thresholds");
   Assert (Check (Workers => 2).Result.Kind = Q.Resource_Limit, "overcommit");
   Assert (Check (C.Proof).Result.Kind = Q.Resource_Limit, "proof memory floor");
   Assert (Check (C.Agent).Result.Kind = Q.Invalid_Request, "missing model identity");
   Assert (Check (Now => 99).Result.Kind = Q.Stale_Evidence and then Check (Now => 111).Result.Kind = Q.Stale_Evidence,
           "future or stale sample");
   Assert (Check (Disk => (True, 2)).Result.Kind = Q.Resource_Limit, "disk floor");
   Assert (Check (Disk => (False, 0)).Result.Kind = Q.Not_Ready, "unknown scratch");
   Value.CPU_Percent := (True, 61);
   Assert (Check.Result.Kind = Q.Resource_Limit, "fractional CPU");
   Value.CPU_Percent := (False, 0);
   Assert (Check.Result.Kind = Q.Not_Ready, "unknown utilization");
   Value.CPU_Percent := (True, 0);
   Policy.Maximum_CPU_Percent := 100;
   Assert (Check.Available.CPU = 3, "interactive reserve");
   Value.Model_Id := To_Unbounded_String (Id);
   Assert (Check.Result.Kind = Q.Integrity_Error, "unexpected model");
   Assert (Check (C.Agent, Model => Id).Result.Kind = Q.Not_Ready, "missing model cost");
   Value.Model_Bytes := (True, R.Amount'Last);
   Assert (Check (C.Agent, Model => Id).Result.Kind = Q.Resource_Limit, "memory overflow");
   Value.Model_Bytes := (True, 1);
   Value.Memory := (True, 20_480 * MiB + 1);
   Assert (Check (C.Agent, Model => Id).Result.Kind = Q.Success
           and then Check (C.Agent, Model => Id).Required.Memory = 16_384 * MiB + 1, "combined model cost");
end Check_Capacity;
