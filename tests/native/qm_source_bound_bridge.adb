with Ada.Command_Line;
with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Hostkit.FS;
with Hostkit.Metadata;
with Interfaces;
with Version.Init;
with Model_Runner.Errors;
with Model_Runner.Framework.Candidates;
with Model_Runner.Framework.Configurations;
with Model_Runner.Framework.Context;
with Model_Runner.Framework.Headless_Operations;
with Model_Runner.Framework.Records;
with Model_Runner.Framework.Repository;
with Model_Runner.Framework.Results;
with Model_Runner.Framework.Stores;
with Model_Runner.Framework.Tasks;
with Model_Runner.Framework.Templates;
with Model_Runner.Framework.Work;
with Model_Runner.Framework.Workspaces;
with Model_Runner.Text;
with Quality_Manager.Candidates;
with Quality_Manager.Dispatch;
with Quality_Manager.Identities;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Integration_Contexts;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Model;
with Quality_Manager.Policies;
with Quality_Manager.Protection;
with Quality_Manager.Results;
with Quality_Manager.Storage;
with Quality_Manager.Storage.Records;
with Quality_Manager.Storage.Schema;
with QM_Qualified_Adapter_Fixture;

--  Real native owner/CLI/authority interoperability with explicitly simulated independent upstream gate witnesses.
--  Source-bound wire interoperability only; not seven-gate qualification, real-model or production evidence.
procedure QM_Source_Bound_Bridge is
   package E renames Model_Runner.Errors;
   package R renames Model_Runner.Framework.Records;
   package S renames Model_Runner.Framework.Stores;
   package T renames Model_Runner.Framework.Tasks;
   package Cn renames Model_Runner.Framework.Candidates;
   package Cf renames Model_Runner.Framework.Configurations;
   package Tp renames Model_Runner.Framework.Templates;
   package Rp renames Model_Runner.Framework.Repository;
   package W renames Model_Runner.Framework.Work;
   package Rs renames Model_Runner.Framework.Results;
   package QStore renames Quality_Manager.Storage;
   package C renames Quality_Manager.Integration_Contracts;
   use type Quality_Manager.Results.Result_Kind;
   use type Interfaces.Unsigned_64;
   LF : constant Character := ASCII.LF;
   Root : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-native-failure-bridge-");
   Project : constant String := Root & "/project";
   Database : constant String := Root & "/authority.database";
   Verifier : constant String := Ada.Command_Line.Argument (1);
   Drift : constant Boolean := Ada.Command_Line.Argument (3) = "original-mode-drift";
   Store : aliased S.Store;
   Change : S.Transaction;
   Status : E.Error_Info;
   QM : QStore.Store;
   Result : Quality_Manager.Results.Operation_Result;
   Native_Task, Baseline, Revision, Policy : Unbounded_String;
   Definition : R.Item;
   Native_Candidate : Cn.Descriptor;
   Execution : Cn.Execution;
   Workspace : Model_Runner.Framework.Workspaces.Workspace;
   Done : W.Report;
   Work : QStore.Schema.Work_Item;
   Mapping : QStore.Schema.Dispatch;
   Subject : Quality_Manager.Candidates.Evidence;
   Bound : Quality_Manager.Integration_Contexts.Context;
   Runner : Quality_Manager.Integrations.Runner.Adapter;
   Outcome : Quality_Manager.Integrations.Runner.Qualified_Outcome;
   Row : QStore.Stored_Entity;
   Original_Files, Proposed_Files : Quality_Manager.Protection.Inventory;

   function Inventory
     (Value : Cn.Source_Inventory; Source, Manifest : Unbounded_String)
      return Quality_Manager.Protection.Inventory is
      Files : Quality_Manager.Protection.Inventory :=
        (Source_Identity => Source, Manifest_Digest => Manifest, Version => 2, others => <>);
      Entry_Value : Cn.Source_File;
   begin
      for Index in 1 .. Cn.File_Count (Value) loop
         Cn.File_At (Value, Index, Entry_Value, Status);
         if E.Is_Error (Status) then raise Program_Error with "native source entry unavailable"; end if;
         Files.Files.Append
           (Quality_Manager.Protection.File_Entry'
              (Path => Entry_Value.Path, SHA256 => Entry_Value.SHA256,
               Size => Interfaces.Unsigned_64 (Entry_Value.Bytes), Executable => Entry_Value.Executable /= 0,
               Kind => Quality_Manager.Protection.Regular_File, Executable_Bits => Entry_Value.Executable));
      end loop;
      return Files;
   end Inventory;
   Fence : Interfaces.Unsigned_64 := 0;
   Generation : Interfaces.Unsigned_64 := 1;
   Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));

   procedure Put (Path, Text : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Text);
      Ada.Text_IO.Close (File);
   end Put;

   function Read (Path : String) return String is
      File : Ada.Text_IO.File_Type;
      Text : Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (File) loop Append (Text, Ada.Text_IO.Get_Line (File)); end loop;
      Ada.Text_IO.Close (File);
      return To_String (Text);
   end Read;

   function File_SHA256 (Path : String) return String is
      package IO renames Ada.Streams.Stream_IO;
      File : IO.File_Type;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. 4_096);
      Last : Ada.Streams.Stream_Element_Offset;
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
   begin
      IO.Open (File, IO.In_File, Path);
      while not IO.End_Of_File (File) loop
         IO.Read (File, Buffer, Last);
         GNAT.SHA256.Update (Hash, Buffer (1 .. Last));
      end loop;
      IO.Close (File);
      return GNAT.SHA256.Digest (Hash);
   end File_SHA256;

   procedure Native_Check (Step : String) is
   begin
      if E.Is_Error (Status) then
         raise Program_Error with Step & ": " & Status.Code'Image & " " & E.Text_Of (Status, "detail");
      end if;
   end Native_Check;

   procedure QM_Check (Step : String) is
   begin
      if Result.Kind /= Quality_Manager.Results.Success then
         raise Program_Error with Step & ": " & Quality_Manager.Results.Message (Result);
      end if;
   end QM_Check;

   type Scripted is new W.Agent_Runner with null record;
   overriding procedure Run
     (Self : Scripted; Prompt_Path, Project : String; Answer : out Unbounded_String; Status : out E.Error_Info);
   overriding procedure Run
     (Self : Scripted; Prompt_Path, Project : String; Answer : out Unbounded_String; Status : out E.Error_Info) is
      pragma Unreferenced (Self);
   begin
      pragma Assert (Ada.Directories.Exists (Prompt_Path));
      Ada.Directories.Create_Path (Project & "/src");
      Put (Project & "/src/hello.adb", "procedure Hello is begin null; end;");
      Answer := To_Unbounded_String ("status: done" & LF & "summary: explicitly scripted interoperability fixture");
      Status := E.Success;
   end Run;

   function Digest (Label : String) return Unbounded_String is (To_Unbounded_String (GNAT.SHA256.Digest (Label)));
   function Quote (Text : String) return String renames Model_Runner.Text.JSON_Quoted;
   function Frame (Name, Text : String) return String is
     (Name & '=' & Ada.Strings.Fixed.Trim (Text'Length'Image, Ada.Strings.Both) & ':' & Text & LF);

   procedure Journal (Stage, Text : String) is
      Receipt : Rs.Result :=
        (Kind => Rs.Diagnostic,
         Producer => To_Unbounded_String (Model_Runner.Framework.Headless_Operations.Producer_Prefix & Stage),
         Summary => To_Unbounded_String ("explicitly simulated headless journal for real owner interoperability"),
         Payload => To_Unbounded_String (Text), Provenance => To_Unbounded_String ("native-bridge-execution"),
         References => Native_Task, others => <>);
   begin
      Rs.Add (Store, Change, Receipt, Status);
      Native_Check ("public headless journal receipt");
      S.Commit (Store, Change, Status);
      Native_Check ("commit public journal receipt");
   end Journal;

   procedure Advance (From, Target : Quality_Manager.Model.Work_State) is
   begin
      QStore.Advance_Candidate (QM, Subject, From, Target, Generation, "bridge-owner", Fence, Now,
                                "explicitly simulated independent upstream owner evidence", Result);
      QM_Check ("candidate progress " & Target'Image);
      Generation := Generation + 1;
   end Advance;
begin
   pragma Assert (Root'Length > 0);
   Ada.Text_IO.Put_Line ("artifact root: " & Root);
   Ada.Directories.Create_Path (Project);
   QStore.Open (QM, Database, True, Result);
   QM_Check ("create independent authority database");
   Version.Init.Init (Project);
   declare
      Template : Tp.Template;
      Registry : Tp.Registry;
      Composed : Tp.Composition;
      Given : Cf.Value_Maps.Map;
      Planned : Cf.Plan;
      Configured : Cf.Outcome;
      Fields : T.Field_Map;
   begin
      Tp.Parse
        ("template = work" & LF & "name = Native Bridge" & LF & "description = Boundary fixture" & LF
         & "version = 1" & LF
         & "task_kind analysis = estimate?" & LF
         & "map task_field.estimate = text" & LF
         & "scalar work.integrate = qualified" & LF & "scalar work.isolation = workspace" & LF
         & "scalar work.backend = copy" & LF & "scalar execution.confine_writes = true" & LF
         & "profile checks = absent: test ! -f " & Root & "/inject-failure" & LF
         & "set execution.allowed = test" & LF
         & "scalar task.profile.analysis = checks" & LF
         & "scalar verification.default = checks" & LF
         & "scalar task.isolation.analysis = workspace" & LF
         & "scalar work.qualification_program = " & Verifier & LF
         & "scalar work.qualification_program_sha256 = " & File_SHA256 (Verifier) & LF
         & "scalar work.qualification_database = " & Database & LF
         & "scalar work.qualification_issuer = simulated-native-authority" & LF,
         "explicit interoperability fixture", Template, Status);
      Native_Check ("parse native template");
      Tp.Add (Registry, Template);
      Tp.Compose (Registry, "work", Composed, Status);
      Native_Check ("compose native template");
      Cf.Prepare (Composed, Project, Given, Planned, Status);
      Native_Check ("prepare native configuration");
      Cf.Initialize (Store, Project, Planned, Configured, Status);
      Native_Check ("initialize native project");
      Ada.Directories.Create_Path (Project & "/src");
      Put (Project & "/src/shared.ads", "package Shared is end Shared;");
      Put (Project & "/src/run.sh", "#!/bin/sh" & LF & "exit 0" & LF);
      pragma Assert (Hostkit.Metadata.Set_Permissions (Project & "/src/run.sh", 8#750#));
      Rp.Keep (Store, Change, Rp.Scan (Project), Status);
      S.Commit (Store, Change, Status);
      Native_Check ("freeze native baseline");
      Fields.Include ("title", "Native integration interoperability");
      Fields.Include ("kind", "analysis");
      T.Create (Store, Change, Fields, "user", "", Native_Task, Status);
      S.Commit (Store, Change, Status);
      Native_Check ("create native task");
      T.Move (Store, Change, To_String (Native_Task), "accepted", "", Status => Status);
      S.Commit (Store, Change, Status);
      Native_Check ("accept native task");
   end;
   T.Definition (Store, To_String (Native_Task), Definition, Status);
   Native_Check ("read native definition");
   Revision := To_Unbounded_String (R.Fingerprint_Of (Definition));
   Baseline := To_Unbounded_String (Rp.Graph_Fingerprint (Rp.Now (Store)));
   Policy := To_Unbounded_String (R.Fingerprint_Of (Cf.Required (Store)));
   W.Execute (Store, To_String (Native_Task), Scripted'(null record),
               Model_Runner.Framework.Context.Profile (Store, ""), Done, Status);
   Native_Check ("execute real native workspace with scripted agent");
   T.Effective (Store, To_String (Native_Task), Definition, Status);
   Native_Check ("read ended execution");
   Execution :=
     (Project_Id => To_Unbounded_String (S.Project_Id (Store)), Task_Id => Native_Task,
      Generation => To_Unbounded_String (R.Get (Definition, "runtime.generation")),
      Workspace_Id => Done.Workspace_Id, Invocation_Id => Done.Invocation_Id);
   Model_Runner.Framework.Workspaces.Read (Store, To_String (Done.Workspace_Id), Workspace, Status);
   Native_Check ("read owned workspace");
   Cn.Export (Store, Execution, Native_Candidate, Status);
   Native_Check ("export immutable real native candidate");
   Journal ("intent", Frame ("schema_version", "1") & Frame ("operation_id", "native-bridge-execution")
     & Frame ("project", Project) & Frame ("task_id", To_String (Native_Task))
     & Frame ("expected_task_revision", To_String (Revision))
     & Frame ("expected_project_identity", S.Project_Id (Store))
     & Frame ("expected_source_fingerprint", To_String (Baseline)) & Frame ("execution_policy", To_String (Policy))
     & Frame ("timeout_seconds", "30") & Frame ("noninteractive", "true"));
   Journal ("invoking", "explicitly simulated original invocation journal");
   Journal ("outcome", "{""schema_version"":1,""kind"":""work-operation"",""operation_id"":""native-bridge-execution"","
     & """project_identity"":" & Quote (S.Project_Id (Store)) & ",""task_id"":" & Quote (To_String (Native_Task))
     & ",""task_revision"":" & Quote (To_String (Revision)) & ",""source_fingerprint"":" & Quote (To_String (Baseline))
     & ",""execution_policy"":" & Quote (To_String (Policy))
     & ",""execution_generation"":" & Quote (To_String (Execution.Generation))
     & ",""workspace_id"":" & Quote (To_String (Execution.Workspace_Id))
     & ",""audit_reference"":" & Quote (To_String (Execution.Invocation_Id))
     & ",""execution_state"":""awaiting_integration"",""result"":""success""}");
   Work :=
     (Work_Id => To_Unbounded_String ("work:native-bridge"),
      Global_Remediation => To_Unbounded_String ("rem:native-bridge"),
      Project => (To_Unbounded_String ("simulated-quality-database"), 1, To_Unbounded_String (Project)),
      Origin => Quality_Manager.Model.Maintenance, Finding_Identities => To_Unbounded_String ("fixture-finding"),
      Improve_Plan_Id => To_Unbounded_String ("PLAN-001"), Improve_Revision => 1,
      Improve_Task_Id => To_Unbounded_String ("IMP-001"),
      Improve_Content_SHA256 => To_Unbounded_String ("plan-content-sha256-v2:" & To_String (Digest ("plan"))),
      Planned_Source_Fingerprint => To_Unbounded_String ("simulated-aq-original-source"),
      Effective_Policy_Digest => To_Unbounded_String ("simulated-aq-quality-policy"),
      Protection_Policy_Digest => Quality_Manager.Protection.Effective_Policy
        (Quality_Manager.Policies.Initial_Maximum, Quality_Manager.Policies.Initial_Maximum).Digest,
      State => Quality_Manager.Model.Executing, others => <>);
   Mapping :=
     (Dispatch_Id => To_Unbounded_String ("dispatch:native-bridge"), Work_Id => Work.Work_Id,
      Logical_Remediation => Work.Global_Remediation, Improve_Task => (Work.Improve_Plan_Id, 1, Work.Improve_Task_Id),
      Native_Task_Id => Native_Task, Authorization_Id => To_Unbounded_String ("fixture-publication"),
      State => Quality_Manager.Model.Published, Active => True);
   QStore.Records.Save (QM, Work, Result); QM_Check ("retain exact coordinator work");
   QStore.Records.Save (QM, Mapping, Result); QM_Check ("retain exact coordinator mapping");
   QStore.Read (QM, To_String (Work.Work_Id), Row, Result); QM_Check ("read frozen coordinator work");
   Subject :=
     (Work_Id => Work.Work_Id,
      Work_Digest => To_Unbounded_String (Quality_Manager.Candidates.Work_Digest (To_String (Row.Payload))),
      Native =>
        (Project_Id => Execution.Project_Id, Task_Id => Execution.Task_Id, Task_Revision => Revision,
         Operation_Id => To_Unbounded_String ("native-bridge-execution"), Source_Fingerprint => Baseline,
         Execution_Policy => Policy, Generation => Interfaces.Unsigned_64'Value (To_String (Execution.Generation)),
         Workspace_Id => Execution.Workspace_Id, Invocation_Id => Execution.Invocation_Id),
      Candidate_Id => To_Unbounded_String (Cn.Identity (Native_Candidate)),
      Manifest_Digest => Digest ("simulated manifest"),
      Request_Digest => Digest ("simulated request"), Candidate_Source => To_Unbounded_String ("integrated-source"),
      Assessment_Run => 3, Preliminary_Report => To_Unbounded_String
        ("preliminary-candidate-sha256-v1:" & To_String (Digest ("simulated preliminary"))),
      Target_Satisfied => True, others => <>);
   declare
      Resource : constant String := "project-execution:" & Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Work.Project.Quality_Database_Id)),
          Quality_Manager.Identities.Number_Value (1), Quality_Manager.Identities.Text_Value (Project)]);
      Approval : QStore.Schema.Approval;
   begin
      QStore.Acquire_Exclusive_Lease (QM, Resource, "bridge-owner", Now, Now + 3_600, Fence, Result);
      QM_Check ("acquire exact coordinator project fence");
      Advance (Quality_Manager.Model.Executing, Quality_Manager.Model.Awaiting_Candidate);
      Advance (Quality_Manager.Model.Awaiting_Candidate, Quality_Manager.Model.Candidate_Assessing);
      Advance (Quality_Manager.Model.Candidate_Assessing, Quality_Manager.Model.Candidate_Verifying);
      declare
         Native_Original : Cn.Source_Inventory;
      begin
         Cn.Inspect_Source (Project, Native_Original, Status);
         Native_Check ("capture complete original native source");
         Original_Files := Inventory (Native_Original, Work.Planned_Source_Fingerprint,
                                     To_Unbounded_String (Cn.Source_Digest (Native_Original)));
         Proposed_Files := Inventory (Cn.Inventory_Of (Native_Candidate), Subject.Candidate_Source,
                                     Subject.Manifest_Digest);
      end;
      QM_Qualified_Adapter_Fixture.Qualify
        (QM, Subject, To_Unbounded_String ("bridge-owner"), Fence, Now, Bound, Result, Original_Files, Proposed_Files);
      QM_Check ("retain simulated independent upstream witnesses and real protection decision");
      Bound.Native (C.Workspace_Directory) := To_Unbounded_String
        (Ada.Directories.Full_Name (To_String (Workspace.Path)));
      Bound.Native (C.Verifier_SHA256) := To_Unbounded_String (File_SHA256 (Verifier));
      Bound.Integration_Approval := To_Unbounded_String ("bridge-exact-integration-grant");
      Approval :=
        (Approval_Id => Bound.Integration_Approval, Project => Work.Project,
         Plan_Id => Work.Improve_Plan_Id, Plan_Revision => 1,
         Content_Digest => To_Unbounded_String (C.Request_Digest (Bound.Native)),
         Authorized_Action => To_Unbounded_String ("qualified-integration-v1"),
         Policy_Digest => Work.Protection_Policy_Digest, Approver => To_Unbounded_String ("operator:interop-fixture"),
         Created_At => Now, Expires_At => Now + 3_600);
      QStore.Records.Save (QM, Approval, Result); QM_Check ("retain exact real native binding grant");
   end;
   Advance (Quality_Manager.Model.Candidate_Verifying, Quality_Manager.Model.Candidate_Qualified);
   Advance (Quality_Manager.Model.Candidate_Qualified, Quality_Manager.Model.Awaiting_Integration);
   S.Close (Store);
   Quality_Manager.Integrations.Runner.Initialize (Runner, Ada.Command_Line.Argument (2));
   QStore.Prepare_Qualified_Integration
     (QM, Quality_Manager.Integration_Contexts.Encode (Bound), Now, Result);
   QM_Check ("retain exact v2 context before first native authorization");
   if Drift then
      pragma Assert (Hostkit.Metadata.Set_Permissions (Project & "/src/run.sh", 8#751#));
   end if;
   Quality_Manager.Dispatch.Integrate_Qualified (QM, Runner, Bound, Now, Outcome, Result);
   if Drift then
      declare
         Refused : constant Boolean := Result.Kind /= Quality_Manager.Results.Success;
         Request_Result : Quality_Manager.Results.Operation_Result;
         Native_Receipt : Rs.Result;
         Authorized : Natural := 0;
      begin
         pragma Assert (Hostkit.Metadata.Set_Permissions (Project & "/src/run.sh", 8#750#));
         pragma Assert (Refused, "original executable-bit drift before first authorization was accepted");
         QStore.Read
           (QM, "integration-authorization:" & To_String (Bound.Native (C.Integration_Operation)),
            Row, Request_Result);
         pragma Assert (Request_Result.Kind = Quality_Manager.Results.Not_Found,
                        "drift minted a coordinator authorization");
         pragma Assert (not Ada.Directories.Exists (Project & "/src/hello.adb")
                        and then Read (Project & "/src/shared.ads") = "package Shared is end Shared;",
                        "refused authorization changed the original source");
         S.Open_To_Read (Store, Project, Status);
         Native_Check ("inspect refused native authorization receipts");
         for Name of S.Names (Store, Model_Runner.Framework.Results_Area) loop
            Rs.Read (Store, Name, Native_Receipt, Status);
            Native_Check ("read refused native receipt");
            if To_String (Native_Receipt.Producer) = "model_runner.qualified-integration/1/authorized" then
               Authorized := Authorized + 1;
            end if;
         end loop;
         S.Close (Store);
         pragma Assert (Authorized = 0, "drift minted a native authorized receipt");
      end;
      Ada.Text_IO.Put_Line ("PASS original executable-bit drift before FIRST authorization refused");
   else
      QM_Check ("actual v2 native integration through trusted coordinator authority");
      pragma Assert (Ada.Directories.Exists (Project & "/src/hello.adb")
                     and then To_String (Outcome.Snapshot.Workspace_State) = "integrated",
                     "positive control did not apply the actual native candidate");
      Ada.Text_IO.Put_Line ("PASS actual native v2 positive control with complete exact-bit inventories");
   end if;
   QStore.Close (QM, Result);
   QM_Check ("close disposable integration authority");
   Ada.Text_IO.Put_Line ("Explicitly scripted coding agent and simulated independent gate witnesses; no model credit");
end QM_Source_Bound_Bridge;
