with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Interfaces;
with Version.Init;
with Model_Runner.Errors;
with Model_Runner.Framework.Candidates;
with Model_Runner.Framework.Configurations;
with Model_Runner.Framework.Context;
with Model_Runner.Framework.Records;
with Model_Runner.Framework.Repository;
with Model_Runner.Framework.Stores;
with Model_Runner.Framework.Tasks;
with Model_Runner.Framework.Templates;
with Model_Runner.Framework.Work;
with Project_Tools.Files;
with Quality_Manager.Candidates;

--  Disposable component fixture: real native workspace/export, explicitly scripted agent, no model qualification.
procedure QM_Owner_Native_Fixture is
   package F renames Model_Runner.Framework;
   package E renames Model_Runner.Errors;
   package C renames Quality_Manager.Candidates;
   Store : aliased F.Stores.Store;
   Change : F.Stores.Transaction;
   Status : E.Error_Info;
   Root : constant String := Ada.Command_Line.Argument (2);
   LF : constant Character := ASCII.LF;

   procedure Must is
   begin
      if E.Is_Error (Status) then
         raise Program_Error with Status.Code'Image & ": " & E.Text_Of (Status, "detail");
      end if;
   end Must;

   procedure Initialize is
      Template : F.Templates.Template;
      Registry : F.Templates.Registry;
      Composed : F.Templates.Composition;
      Given : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Plan;
      Configured : F.Configurations.Outcome;
   begin
      Version.Init.Init (Root);
      F.Templates.Parse
        ("template = owner-checks" & LF & "name = Owner checks fixture" & LF
         & "description = Explicitly scripted component test" & LF & "version = 1" & LF
         & "task_kind remediation = acceptance, notes?" & LF & "scalar work.isolation = workspace" & LF
         & "scalar work.backend = copy" & LF & "scalar work.integrate = qualified" & LF
         & "scalar work.qualification_program = /usr/bin/false" & LF
         & "scalar work.qualification_program_sha256 = "
         & GNAT.SHA256.Digest (Project_Tools.Files.Read_Raw_File ("/usr/bin/false")) & LF
         & "scalar work.qualification_database = " & Ada.Directories.Containing_Directory (Root) & "/denied.db" & LF
         & "scalar work.qualification_issuer = explicitly-denying-component-fixture" & LF
         & "scalar execution.confine_writes = true" & LF
         & "profile checks = exists: test -f src/hello.adb" & LF & "set execution.allowed = test" & LF
         & "scalar verification.default = checks" & LF,
         "explicit owner checks fixture", Template, Status);
      Must;
      F.Templates.Add (Registry, Template);
      F.Templates.Compose (Registry, "owner-checks", Composed, Status);
      Must;
      F.Configurations.Prepare (Composed, Root, Given, Planned, Status);
      Must;
      F.Configurations.Initialize (Store, Root, Planned, Configured, Status);
      Must;
      F.Repository.Keep (Store, Change, F.Repository.Scan (Root), Status);
      Must;
      F.Stores.Commit (Store, Change, Status);
      Must;
      F.Stores.Close (Store);
   end Initialize;

   procedure Create_Task is
      Recovery : F.Stores.Recovery_Report;
      Fields : F.Tasks.Field_Map;
      Id : Unbounded_String;
   begin
      F.Stores.Open (Store, Root, Recovery, Status);
      Must;
      Fields.Include ("title", "Repair the source within the approved scope");
      Fields.Include ("kind", "remediation");
      Fields.Include ("acceptance", "Correct src/hello.adb and preserve existing checks");
      F.Tasks.Create (Store, Change, Fields, "fixture", "", Id, Status);
      Must;
      F.Stores.Commit (Store, Change, Status);
      Must;
      F.Stores.Close (Store);
      Ada.Text_IO.Put_Line (To_String (Id));
   end Create_Task;

   type Scripted is new F.Work.Agent_Runner with null record;
   overriding procedure Run
     (Self : Scripted; Prompt_Path, Project : String; Answer : out Unbounded_String; Status : out E.Error_Info);
   overriding procedure Run
     (Self : Scripted; Prompt_Path, Project : String; Answer : out Unbounded_String; Status : out E.Error_Info) is
      pragma Unreferenced (Self);
   begin
      pragma Assert (Ada.Directories.Exists (Prompt_Path));
      if Ada.Command_Line.Argument (1) = "retry" then
         pragma Assert (Ada.Strings.Fixed.Index
           (Project_Tools.Files.Read_Raw_File (Prompt_Path), "Rejected candidate ") > 0,
            "a retry must receive the independent failure in its prompt");
      end if;
      Project_Tools.Files.Write_Raw_File
        (Project & "/src/hello.adb", Project_Tools.Files.Read_Raw_File (Ada.Command_Line.Argument (4)));
      Answer := To_Unbounded_String ("status: done" & LF & "summary: explicitly scripted owner component fixture");
      Append (Answer, LF & "changed_files: src/hello.adb");
      Status := E.Success;
   end Run;

   procedure Execute is
      Recovery : F.Stores.Recovery_Report;
      Definition : F.Records.Item;
      Done : F.Work.Report;
      Execution : F.Candidates.Execution;
      Candidate : F.Candidates.Descriptor;
      Subject : C.Evidence;
      Revision, Baseline, Policy : Unbounded_String;
      Native_Task : constant String := Ada.Command_Line.Argument (3);
   begin
      F.Stores.Open (Store, Root, Recovery, Status);
      Must;
      if Ada.Command_Line.Argument (1) = "retry" then
         pragma Assert (F.Tasks.Ready (Store, Native_Task).Ready, "correction did not restore readiness");
      else
         F.Tasks.Move (Store, Change, Native_Task, "accepted", "", Status => Status);
         Must;
         F.Stores.Commit (Store, Change, Status);
         Must;
      end if;
      F.Tasks.Definition (Store, Native_Task, Definition, Status);
      Must;
      Revision := To_Unbounded_String (F.Records.Fingerprint_Of (Definition));
      Baseline := To_Unbounded_String (F.Repository.Graph_Fingerprint (F.Repository.Now (Store)));
      Policy := To_Unbounded_String (F.Records.Fingerprint_Of (F.Configurations.Required (Store)));
      F.Work.Execute (Store, Native_Task, Scripted'(null record), F.Context.Profile (Store, ""), Done, Status);
      Must;
      pragma Assert (To_String (Done.Final_State) = "verification",
                     "actual scripted execution ended in " & To_String (Done.Final_State)
                     & ": " & To_String (Done.Reason) & " " & To_String (Done.Summary));
      F.Tasks.Effective (Store, Native_Task, Definition, Status);
      Must;
      Execution :=
        (To_Unbounded_String (F.Stores.Project_Id (Store)), To_Unbounded_String (Native_Task),
         To_Unbounded_String (F.Records.Get (Definition, "runtime.generation")), Done.Workspace_Id, Done.Invocation_Id);
      F.Candidates.Export (Store, Execution, Candidate, Status);
      Must;
      Subject :=
        (Work_Id => To_Unbounded_String ("fixture-work"),
         Work_Digest => To_Unbounded_String (GNAT.SHA256.Digest ("explicit scripted component fixture")),
         Native =>
           (Project_Id => Execution.Project_Id, Task_Id => Execution.Task_Id, Task_Revision => Revision,
            Operation_Id => To_Unbounded_String ("explicit-scripted-owner-fixture"),
            Source_Fingerprint => Baseline, Execution_Policy => Policy,
            Generation => Interfaces.Unsigned_64'Value (To_String (Execution.Generation)),
            Workspace_Id => Execution.Workspace_Id, Invocation_Id => Execution.Invocation_Id),
         Candidate_Id => To_Unbounded_String (F.Candidates.Identity (Candidate)), others => <>);
      F.Stores.Close (Store);
      Ada.Text_IO.Put_Line (C.Encode (Subject));
   end Execute;
begin
   pragma Assert (Ada.Command_Line.Argument_Count = 2 or else Ada.Command_Line.Argument_Count = 4);
   if Ada.Command_Line.Argument (1) = "initialize" then Initialize;
   elsif Ada.Command_Line.Argument (1) = "create-task" then Create_Task;
   elsif Ada.Command_Line.Argument (1) in "execute" | "retry" then Execute;
   else raise Constraint_Error with "unsupported fixture operation";
   end if;
end QM_Owner_Native_Fixture;
