with Quality_Manager.Resources.Native;
with Model_Runner.Memory;

separate (QM_Native_Workflow_Tests)
procedure Check_Resources (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package R renames Quality_Manager.Resources;
   package Q renames Quality_Manager.Results;
   package M renames Model_Runner.Memory;
   use type Q.Result_Kind;
   use type R.Amount;
   use type R.Snapshot;
   Sample, Original : R.Snapshot;
   Model : M.Plan;
   Session : M.Session_Plan;
   Status : E.Error_Info;
   Result : Q.Operation_Result;
   Root : constant String := To_String (Sandbox);
   Id : constant String := GNAT.SHA256.Digest ("fixture-model-and-settings");
begin
   R.Native.Observe (Root & "/missing", Sample, Result);
   Assert (Result.Kind /= Q.Success and then Sample.Version = 0, "missing volume accepted");
   R.Native.Observe (Root, Sample, Result);
   Assert (Result.Kind = Q.Success and then Sample.Disk.Known and then Sample.Memory.Known
           and then Sample.Processors.Known and then not Sample.CPU_Percent.Known
           and then not Sample.Model_Bytes.Known, "actual Linux capabilities");
   Original := Sample;
   Sample.Version := 2;
   Assert (R.Validate (Sample, Root, "").Kind = Q.Incompatible_Contract, "version");
   Sample := Original;
   Assert (R.Validate (Sample, Root & "/other", "").Kind = Q.Integrity_Error, "workspace mismatch");
   Sample.Memory := (False, 0);
   Assert (R.Validate (Sample, Root, "").Kind = Q.Success and then not Sample.Memory.Known, "invented capacity");
   Sample.Memory := (False, 10);
   Assert (R.Validate (Sample, Root, "").Kind = Q.Invalid_Request, "unverified measurement");
   Sample := Original;
   R.Native.Attach (Sample, Id, Id, Model, Session, Result);
   Assert (Result.Kind = Q.Not_Ready and then Sample = Original, "missing plan");
   Model.File_Backed_Bytes := 100;
   Model.Copied_Bytes := 200;
   Session.KV_Cache_Bytes := 400;
   M.Finalize_Plan (Model, Status);
   Assert (E.Is_Ok (Status), "owner model plan");
   M.Finalize_Session_Plan (Session, Status);
   Assert (E.Is_Ok (Status), "owner session plan");
   R.Native.Attach (Sample, Id, "wrong", Model, Session, Result);
   Assert (Result.Kind = Q.Integrity_Error and then Sample = Original, "model substitution");
   Model.Total_Resident := 1;
   R.Native.Attach (Sample, Id, Id, Model, Session, Result);
   Assert (Result.Kind = Q.Not_Ready and then Sample = Original, "plan substitution");
   M.Finalize_Plan (Model, Status);
   Model.File_Backed_Bytes := R.Amount'Last;
   R.Native.Attach (Sample, Id, Id, Model, Session, Result);
   Assert (Result.Kind = Q.Not_Ready and then Sample = Original, "wrapped resident bytes");
   Model.File_Backed_Bytes := 100;
   R.Native.Attach (Sample, Id, Id, Model, Session, Result);
   Assert (Result.Kind = Q.Success and then Sample.Model_Bytes.Known and then Sample.Model_Bytes.Value = 730
           and then R.Validate (Sample, Root, Id).Kind = Q.Success, "owner plan and mapping envelope");
end Check_Resources;
