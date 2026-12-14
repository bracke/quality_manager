with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Hostkit.FS;
with Hostkit.Metadata;
with Interfaces;
with Version.Init;
with Model_Runner.Errors;
with Model_Runner.Framework;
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
with Quality_Manager.Integrations.Runner.Candidate_Checks;
with Quality_Manager.Integrations.Runner.Source_Inventories;
with Quality_Manager.Qualification;
with Quality_Manager.Protection;
with Quality_Manager.Results;

--  Actual native SDK and independent command checks with a scripted coding agent and simulated headless journal.
--  Only this disposable component fixture constructs the simulated journal through public Results.Add.
--  This is not a real-model remediation, complete seven-gate qualification or integration authority.
procedure QM_Native_Candidate_Checks_Tests is
   package F renames Model_Runner.Framework;
   package E renames Model_Runner.Errors;
   package S renames F.Stores;
   package R renames F.Records;
   package T renames F.Tasks;
   package Cn renames F.Candidates;
   package Cf renames F.Configurations;
   package Tp renames F.Templates;
   package Rp renames F.Repository;
   package Rs renames F.Results;
   package W renames F.Work;
   package C renames Quality_Manager.Candidates;
   package N renames Quality_Manager.Integrations.Runner;
   package V renames N.Candidate_Checks;
   package SI renames N.Source_Inventories;
   package Q renames Quality_Manager.Qualification;
   use type Quality_Manager.Results.Result_Kind;
   use type Q.Producer_Kind;
   use type Q.Gate_State;
   use type Interfaces.Unsigned_64;
   Store : aliased S.Store;
   Change : S.Transaction;
   Status : E.Error_Info;
   Root : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-native-candidate-checks-owner-");
   Project : constant String := Root & "/project";
   Operation : constant String := "simulated-component-operation";
   Native_Task, Revision, Baseline, Policy, Sealed, Active : Unbounded_String;
   Definition : R.Item;
   Done : W.Report;
   Execution : Cn.Execution;
   Candidate : Cn.Descriptor;
   Subject : C.Evidence;
   Runner : N.Adapter;
   Report : V.Report;
   Result : Quality_Manager.Results.Operation_Result;
   Before, First : Unbounded_String;
   LF : constant Character := ASCII.LF;

   procedure Put (Path, Raw : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Raw);
      Ada.Text_IO.Close (File);
   end Put;

   procedure Must (Step : String) is
   begin
      if E.Is_Error (Status) then
         raise Program_Error with Step & ": " & Status.Code'Image & " " & E.Text_Of (Status, "detail");
      end if;
   end Must;

   function Snapshot return String is
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
      Row : R.Item;
   begin
      S.Open_To_Read (Store, Project, Status);
      Must ("open component state snapshot");
      for Area in F.Area loop
         for Name of S.Names (Store, Area) loop
            S.Read (Store, Area, Name, Row, Status);
            Must ("read component state snapshot");
            GNAT.SHA256.Update (Hash, Area'Image & ASCII.NUL & Name & ASCII.NUL & R.Serialize (Row));
         end loop;
      end loop;
      S.Close (Store);
      return GNAT.SHA256.Digest (Hash);
   end Snapshot;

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
      pragma Assert (Hostkit.Metadata.Set_Permissions (Project & "/tool.sh", 8#750#));
      Answer := To_Unbounded_String ("status: done" & LF & "summary: explicitly scripted SDK component fixture");
      Status := E.Success;
   end Run;

   function Quote (Raw : String) return String renames Model_Runner.Text.JSON_Quoted;
   function Frame (Name, Raw : String) return String is
     (Name & '=' & Ada.Strings.Fixed.Trim (Raw'Length'Image, Ada.Strings.Both) & ':' & Raw & LF);

   procedure Journal (Stage, Raw : String) is
      Value : Rs.Result :=
        (Kind => Rs.Diagnostic,
         Producer => To_Unbounded_String (F.Headless_Operations.Producer_Prefix & Stage),
         Summary => To_Unbounded_String ("explicitly simulated component headless operation"),
         Payload => To_Unbounded_String (Raw), Provenance => To_Unbounded_String (Operation),
         References => Native_Task, others => <>);
   begin
      Rs.Add (Store, Change, Value, Status);
      Must ("add simulated component journal through owner API");
      S.Commit (Store, Change, Status);
      Must ("commit simulated component journal");
   end Journal;

   procedure Check (Verification : String; Passes : Boolean) is
      Previous : constant String := Snapshot;
   begin
      V.Inspect (Runner, Project, Subject, Verification, Q.Policy_Binding ("component-policy"), Report, Result);
      pragma Assert ((Result.Kind = Quality_Manager.Results.Success) = Passes,
                     "actual SDK boundary: " & Quality_Manager.Results.Message (Result));
      if not Passes then
         pragma Assert (V.Payload (Report) = "" and then V.Witness_Of (Report).Producer = Q.No_Producer
                          and then V.Witness_Of (Report).State = Q.Missing_Evidence);
      end if;
      pragma Assert (Snapshot = Previous, "SDK inspection changed primary native component records");
   end Check;

   procedure Check_Source (Passes : Boolean; Project_Path : String := Project) is
      Value : SI.Report;
      Previous : constant String := Snapshot;
      Expected : Cn.Source_Inventory;
      File_Data : Cn.Source_File;
      Original_Mode, Proposed_Mode : Boolean := False;
   begin
      SI.Inspect
        (Runner, Ada.Command_Line.Argument (2), Project_Path, "simulated-component-original-AQ-source",
         Subject, Value, Result);
      pragma Assert ((Result.Kind = Quality_Manager.Results.Success) = Passes,
                     "actual native source capture: " & Quality_Manager.Results.Message (Result));
      if Passes then
         Expected := Cn.Inventory_Of (Candidate);
         pragma Assert (SI.Native_Source_Digest (Value, False) = Cn.Source_Digest (Expected));
         pragma Assert (SI.Candidate_Root (Value) = To_String (Sealed));
         declare
            Files : constant Quality_Manager.Protection.Inventory := SI.Proposed (Value);
         begin
            pragma Assert (Natural (Files.Files.Length) = Cn.File_Count (Expected));
            for Index in 1 .. Cn.File_Count (Expected) loop
               Cn.File_At (Expected, Index, File_Data, Status);
               Must ("read direct owner source entry");
               pragma Assert (Files.Files (Index).Path = File_Data.Path);
               pragma Assert (Files.Files (Index).SHA256 = File_Data.SHA256);
               pragma Assert (Files.Files (Index).Size = Interfaces.Unsigned_64 (File_Data.Bytes));
               pragma Assert (Files.Files (Index).Executable_Bits = File_Data.Executable);
               if File_Data.Path = "tool.sh" then
                  Proposed_Mode := File_Data.Executable = 8#110#;
               end if;
            end loop;
         end;
         for File_Value of SI.Original (Value).Files loop
            if File_Value.Path = "tool.sh" then Original_Mode := File_Value.Executable_Bits = 8#111#; end if;
         end loop;
         pragma Assert (Original_Mode and then Proposed_Mode, "actual source capture lost the 0751 -> 0750 change");
         Cn.Inspect_Source (Project, Expected, Status);
         Must ("capture direct original owner source");
         pragma Assert (SI.Native_Source_Digest (Value, True) = Cn.Source_Digest (Expected));
      else
         pragma Assert (not SI.Is_Present (Value) and then SI.Payload (Value) = "");
      end if;
      pragma Assert (Snapshot = Previous, "source SDK changed primary native component records");
   end Check_Source;
begin
   pragma Assert (Ada.Command_Line.Argument_Count in 1 .. 2 and then Root'Length > 0);
   Ada.Text_IO.Put_Line ("component fixture: " & Root);
   Ada.Directories.Create_Path (Project);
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
        ("template = work" & LF & "name = Candidate Check SDK" & LF & "description = Component fixture" & LF
         & "version = 1" & LF & "task_kind analysis = estimate?" & LF & "map task_field.estimate = text" & LF
         & "scalar work.isolation = workspace" & LF & "scalar work.backend = copy" & LF
         & "profile checks = exists: test -f src/hello.adb" & LF & "set execution.allowed = test" & LF
         & "scalar verification.default = checks" & LF,
         "explicit owner component fixture", Template, Status);
      Must ("parse component template");
      Tp.Add (Registry, Template);
      Tp.Compose (Registry, "work", Composed, Status);
      Must ("compose component template");
      Cf.Prepare (Composed, Project, Given, Planned, Status);
      Must ("prepare component configuration");
      Cf.Initialize (Store, Project, Planned, Configured, Status);
      Must ("initialize component project");
      Ada.Directories.Create_Path (Project & "/src");
      Put (Project & "/src/registered.adb", "procedure Registered is begin null; end Registered;");
      Put (Project & "/tool.sh", "#!/bin/sh" & LF & "exit 0" & LF);
      pragma Assert (Hostkit.Metadata.Set_Permissions (Project & "/tool.sh", 8#751#));
      Rp.Keep (Store, Change, Rp.Scan (Project), Status);
      S.Commit (Store, Change, Status);
      Must ("retain registered component source");
      Fields.Include ("title", "Independent native candidate SDK check");
      Fields.Include ("kind", "analysis");
      T.Create (Store, Change, Fields, "user", "", Native_Task, Status);
      S.Commit (Store, Change, Status);
      Must ("create component task");
      T.Move (Store, Change, To_String (Native_Task), "accepted", "", Status => Status);
      S.Commit (Store, Change, Status);
      Must ("accept component task");
   end;
   T.Definition (Store, To_String (Native_Task), Definition, Status);
   Must ("read component task definition");
   Revision := To_Unbounded_String (R.Fingerprint_Of (Definition));
   Baseline := To_Unbounded_String (Rp.Graph_Fingerprint (Rp.Now (Store)));
   Policy := To_Unbounded_String (R.Fingerprint_Of (Cf.Required (Store)));
   W.Execute (Store, To_String (Native_Task), Scripted'(null record), F.Context.Profile (Store, ""), Done, Status);
   Must ("execute scripted component agent with actual native command verification");
   pragma Assert (Length (Done.Evidence_Id) > 0 and then To_String (Done.Final_State) = "verification");
   T.Effective (Store, To_String (Native_Task), Definition, Status);
   Must ("read component execution");
   Execution :=
     (To_Unbounded_String (S.Project_Id (Store)), Native_Task,
      To_Unbounded_String (R.Get (Definition, "runtime.generation")), Done.Workspace_Id, Done.Invocation_Id);
   Cn.Export (Store, Execution, Candidate, Status);
   Must ("export actual native component candidate");
   Sealed := To_Unbounded_String (Cn.Source_Root (Store, Candidate));
   declare
      Space : F.Workspaces.Workspace;
   begin
      F.Workspaces.Read (Store, To_String (Done.Workspace_Id), Space, Status);
      Must ("read active component workspace");
      Active := Space.Path;
   end;
   Journal ("intent", Frame ("schema_version", "1") & Frame ("operation_id", Operation)
     & Frame ("project", Project) & Frame ("task_id", To_String (Native_Task))
     & Frame ("expected_task_revision", To_String (Revision))
     & Frame ("expected_project_identity", S.Project_Id (Store))
     & Frame ("expected_source_fingerprint", To_String (Baseline)) & Frame ("execution_policy", To_String (Policy))
     & Frame ("timeout_seconds", "30") & Frame ("noninteractive", "true"));
   Journal ("invoking", "explicitly simulated component invocation journal");
   Journal ("outcome", "{""schema_version"":1,""kind"":""work-operation"",""operation_id"":" & Quote (Operation)
     & ",""project_identity"":" & Quote (S.Project_Id (Store)) & ",""task_id"":" & Quote (To_String (Native_Task))
     & ",""task_revision"":" & Quote (To_String (Revision)) & ",""effective_task_revision"":""component-effective"""
     & ",""source_fingerprint"":" & Quote (To_String (Baseline)) & ",""execution_policy"":" & Quote (To_String (Policy))
     & ",""execution_generation"":" & Quote (To_String (Execution.Generation))
     & ",""workspace_id"":" & Quote (To_String (Execution.Workspace_Id))
     & ",""audit_reference"":" & Quote (To_String (Execution.Invocation_Id))
     & ",""execution_state"":""awaiting_integration"",""native_task_state"":""verification"","
     & """core_state"":""verification"",""workspace_state"":""active"",""ready"":false,""result"":""success""}");
   Subject :=
     (Work_Id => To_Unbounded_String ("component-work"),
      Work_Digest => To_Unbounded_String (GNAT.SHA256.Digest ("work")),
      Native =>
        (Project_Id => Execution.Project_Id, Task_Id => Native_Task, Task_Revision => Revision,
         Operation_Id => To_Unbounded_String (Operation), Source_Fingerprint => Baseline, Execution_Policy => Policy,
         Generation => Interfaces.Unsigned_64'Value (To_String (Execution.Generation)),
         Workspace_Id => Execution.Workspace_Id, Invocation_Id => Execution.Invocation_Id),
      Candidate_Id => To_Unbounded_String (Cn.Identity (Candidate)),
      Manifest_Digest => To_Unbounded_String (GNAT.SHA256.Digest ("simulated component AQ manifest")),
      Request_Digest => To_Unbounded_String (GNAT.SHA256.Digest ("simulated component AQ request")),
      Candidate_Source => To_Unbounded_String ("simulated-component-AQ-source"), Assessment_Run => 2,
      Preliminary_Report => To_Unbounded_String
        ("preliminary-candidate-sha256-v1:" & GNAT.SHA256.Digest ("simulated component Improve report")),
      Target_Satisfied => True, others => <>);
   S.Close (Store);
   N.Initialize (Runner, "", Candidate_Evidence_Executable => Ada.Command_Line.Argument (1));
   Before := To_Unbounded_String (Snapshot);
   Check (To_String (Done.Evidence_Id), True);
   First := To_Unbounded_String (V.Payload (Report));
   Check (To_String (Done.Evidence_Id), True);
   pragma Assert (V.Payload (Report) = To_String (First), "actual native receipt replay changed");
   if Ada.Command_Line.Argument_Count = 2 then
      Check_Source (True);
      Check_Source (True);
      Check_Source (False, Project & "/absent");
      pragma Assert (not Ada.Directories.Exists (Project & "/absent"));
   end if;
   Check ("VER-999999", False);
   Put (To_String (Active) & "/src/hello.adb", "procedure Hello is begin raise Program_Error; end;");
   Check (To_String (Done.Evidence_Id), False);
   if Ada.Command_Line.Argument_Count = 2 then Check_Source (False); end if;
   Put (To_String (Active) & "/src/hello.adb", "procedure Hello is begin null; end;");
   Put (To_String (Sealed) & "/src/hello.adb", "procedure Hello is begin raise Program_Error; end;");
   Check (To_String (Done.Evidence_Id), False);
   if Ada.Command_Line.Argument_Count = 2 then Check_Source (False); end if;
   Put (To_String (Sealed) & "/src/hello.adb", "procedure Hello is begin null; end;");
   Subject.Native.Operation_Id := To_Unbounded_String ("absent-operation");
   Check (To_String (Done.Evidence_Id), False);
   Subject.Native.Operation_Id := To_Unbounded_String (Operation);
   declare
      Original_Path : constant String := Ada.Environment_Variables.Value ("PATH");
   begin
      Ada.Environment_Variables.Set ("PATH", Original_Path & ":/unrelated-native-check-prefix");
      N.Initialize (Runner, "", Candidate_Evidence_Executable => Ada.Command_Line.Argument (1));
      Ada.Environment_Variables.Set ("PATH", Original_Path);
      Check (To_String (Done.Evidence_Id), False);
      N.Initialize (Runner, "", Candidate_Evidence_Executable => Ada.Command_Line.Argument (1));
   end;
   Check (To_String (Done.Evidence_Id), True);
   pragma Assert (Snapshot = To_String (Before), "native primary component records changed across acceptance");
   Ada.Text_IO.Put_Line ("PASS actual native SDK checks, replay and refusals; scripted agent/simulated journal only");
   Ada.Text_IO.Put_Line ("No real-model, complete qualification or integration authority claim.");
end QM_Native_Candidate_Checks_Tests;
