with Quality_Manager.Storage.Portfolio.Overlays;
with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada_Quality.Assessment_Operations;
with Ada_Quality.Candidate_Sources;
with Ada_Quality.Checks;
with Ada_Quality.Operation_Inputs;
with Ada_Quality.Storage.Assessments;
with Ada_Quality.Storage.Operations;
with Ada_Quality.Storage.Registry;
with Ada_Quality.Types;
with Improve.Model;
with Improve.Operations.Planning;
with Improve.Operations.Publication;
with Improve.Source_Bindings;
with Interfaces;
with GNAT.SHA256;
with Hostkit.Metadata;
with Project_Tools.Files;
with Quality_Manager.Candidates;
with Quality_Manager.Identities;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Model;
with Quality_Manager.Qualification;
with Quality_Manager.Source_Bindings;
with Quality_Manager.Storage.Schema;
with Quality_Manager.Storage.Records;

separate (QM_Owner_Candidate_Checks_Tests)
procedure Check_Owners is
   package C renames Quality_Manager.Candidates;
   package P renames Quality_Manager.Integrations.Processes;
   package S renames Quality_Manager.Storage;
   package Q renames Quality_Manager.Qualification;
   package AO renames Ada_Quality.Assessment_Operations;
   package ASO renames Ada_Quality.Storage.Operations;
   use type Interfaces.Unsigned_64;
   use type Q.Gate_Kind;
   use type Q.Gate_State;
   use type Q.Producer_Kind;
   use Quality_Manager.Model;
   Project : constant String := Root & "/project";
   Replacement : constant String := Root & "/replacement.adb";
   LF : constant Character := ASCII.LF;
   Policy : constant Ada_Quality.Policy.Quality_Policy := Ada_Quality.Policy.Default;
   Quality_Store : Ada_Quality.Storage.Store;
   Store : S.Store;
   Project_Id, Baseline : Positive;
   Quality_Identity : Unbounded_String;
   Plan : Improve.Model.Plan_Revision;
   Task_Id : Unbounded_String;
   Publication : Improve.Operations.Publication.Result;
   Binding : Improve.Source_Bindings.Snapshot;
   Work : S.Schema.Work_Item;
   Dispatch : S.Schema.Dispatch;
   Candidate : C.Evidence;
   Row : S.Stored_Entity;
   Fence : Interfaces.Unsigned_64;
   Generation : Interfaces.Unsigned_64 := 1;
   Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));

   procedure Must (Step : String) is
   begin
      pragma Assert (Result.Kind = Quality_Manager.Results.Success,
                     Step & ": " & Result.Kind'Image & " " & Quality_Manager.Results.Message (Result));
   end Must;

   function Native (Arguments : P.String_Vectors.Vector) return String is
      Request : P.Request;
      Outcome : P.Execution_Result;
   begin
      Request.Executable := To_Unbounded_String (Ada.Command_Line.Argument (1));
      Request.Arguments := Arguments;
      Request.Working_Directory := To_Unbounded_String (Root);
      Request.Environment.Append (To_Unbounded_String ("PATH=" & Ada.Environment_Variables.Value ("PATH")));
      P.Execute (Request, Outcome);
      pragma Assert (Outcome.Started and then Outcome.Exit_Status = 0 and then not Outcome.Timed_Out,
                     "actual native fixture failed: " & To_String (Outcome.Error_Output));
      return Ada.Strings.Fixed.Trim (To_String (Outcome.Standard_Output), Ada.Strings.Both);
   end Native;

   procedure Prepare_Baseline is
      Value : Ada_Quality.Types.Assessment;
      Arguments : P.String_Vectors.Vector;
      Ignore : Unbounded_String;
   begin
      Ada.Directories.Create_Path (Project & "/src");
      Project_Tools.Files.Write_Raw_File
        (Project & "/alire.toml",
         "name = ""owner_fixture""" & LF & "description = ""Independent owner component fixture""" & LF
         & "version = ""0.1.0-dev""" & LF
         & "authors = [""Owner tests""]" & LF & "licenses = ""MIT""" & LF
         & "maintainers = [""Owner tests <owner@example.invalid>""]" & LF
         & "maintainers-logins = [""owner-tests""]" & LF & "tags = [""test""]" & LF);
      Project_Tools.Files.Write_Raw_File
        (Project & "/src/hello.adb",
         "procedure Hello is" & LF & "begin" & LF & ASCII.HT & "null;" & LF & "end Hello;" & LF);
      Project_Tools.Files.Write_Raw_File
        (Replacement, "procedure Hello is" & LF & "begin" & LF & "   null;" & LF & "end Hello;" & LF);
      Project_Tools.Files.Write_Raw_File
        (Project & "/owner_fixture.gpr",
         "project Owner_Fixture is" & LF & "   for Source_Dirs use (""src"");" & LF
         & "   for Object_Dir use ""obj"";" & LF & "   for Exec_Dir use ""bin"";" & LF
         & "   for Main use (""hello.adb"");" & LF & "end Owner_Fixture;" & LF);
      --  Resolve the real toolchain/lock state before freezing the baseline and Improve working-source identity.
      pragma Assert (Ada_Quality.Checks.Current_Toolchain_Fingerprint (Project)'Length > 0);
      Arguments.Append (To_Unbounded_String ("initialize"));
      Arguments.Append (To_Unbounded_String (Project));
      Ignore := To_Unbounded_String (Native (Arguments));
      Ada_Quality.Storage.Open (Quality_Store, Quality);
      Project_Id := Ada_Quality.Storage.Registry.Add_Project (Quality_Store, Project);
      Quality_Identity := To_Unbounded_String (ASO.Database_Identity (Quality_Store));
      Baseline := Ada_Quality.Storage.Assessments.Start
        (Quality_Store, Project_Id, Ada_Quality.Checks.Source_Fingerprint (Project),
         Ada_Quality.Policy.Fingerprint (Policy));
      Value := Ada_Quality.Checks.Assess (Project_Id, Project, Policy);
      Value.Id := Baseline;
      pragma Assert (Ada_Quality.Storage.Assessments.Publish (Quality_Store, Value) = Baseline);
      Ada_Quality.Storage.Close (Quality_Store);
      Ada.Text_IO.Put_Line ("actual baseline assessed");
   end Prepare_Baseline;

   procedure Prepare_Plan is
   begin
      Plan := Improve.Operations.Planning.Generate
        (State, Quality, Ada.Strings.Fixed.Trim (Project_Id'Image, Ada.Strings.Both), Baseline, Settings,
         Dry_Run => False, Include_Native_Binding => True).Plan;
      pragma Assert (not Plan.Tasks.Is_Empty, "actual baseline generated no remediation task");
      for Task_Value of Plan.Tasks loop
         for Path of Task_Value.Relevant_Files loop
            if Path = "src/hello.adb" then Task_Id := Task_Value.Id; exit; end if;
         end loop;
         exit when Length (Task_Id) > 0;
      end loop;
      pragma Assert (Length (Task_Id) > 0, "actual source finding generated no scoped task");
      Plan := Improve.Operations.Planning.Approve
        (State, To_String (Plan.Plan_Id), Plan.Revision, Improve.Model.Plan_Content_Fingerprint (Plan));
      Publication := Improve.Operations.Publication.Run
        (State, Quality, To_String (Plan.Plan_Id), Plan.Revision, To_String (Task_Id), "auto", False);
      Binding := Improve.Source_Bindings.Capture (Project, State, To_String (Plan.Baseline.Source_Id));
      Ada.Text_IO.Put_Line ("actual bound plan approved and published");
   end Prepare_Plan;

   procedure Check_Overlay (Subject : Ada_Quality.Candidate_Sources.View) is
      package G renames Quality_Manager.Storage.Portfolio;
      package Overlay renames G.Overlays;
      package Files renames Project_Tools.Files;
      Consumer : constant String := Root & "/consumer";
      Original : constant String := Files.Read_Raw_File (Project & "/src/hello.adb");
      Manifest : constant String := Files.Read_Raw_File (Project & "/alire.toml");
      Stage : Overlay.Workspace;
      Input : G.AQ.Inventory;
      Expected : constant String := To_String (Candidate.Candidate_Id);
      Saved : Unbounded_String;
      procedure Deny (Source, Id : String) is
      begin
         Overlay.Prepare (Stage, Input, "owner_fixture", Source, Id, Subject);
         raise Program_Error with "accepted a foreign dependency binding";
      exception
         when G.Unavailable => pragma Assert (Overlay.Path (Stage) = "");
      end Deny;
   begin
      Ada.Directories.Create_Path (Consumer & "/alire");
      Files.Write_Raw_File
        (Consumer & "/alire.toml", "name = ""consumer""" & LF & "version = ""0.1.0""" & LF
         & "[[depends-on]]" & LF & "owner_fixture = ""*""" & LF & "[[pins]]" & LF
         & "owner_fixture = { path = ""../project"" }" & LF);
      Files.Write_Raw_File
        (Consumer & "/alire/alire.lock", "[solution]" & LF & "[solution.context]" & LF & "solved = true" & LF
         & "[[solution.state]]" & LF & "crate = ""owner_fixture""" & LF & "transitivity = ""direct""" & LF
         & "versions = ""*""" & LF & "fulfilment = ""linked""" & LF & "[solution.state.link]" & LF
         & "path = ""../project""" & LF);
      Input := G.AQ.Inspect (Consumer, G.AQ.Production);
      declare
         Source : constant String := To_String (Input.Dependencies.First_Element.Source_Identity);
      begin
         Deny ("wrong", Expected);
         Deny (Source, String'(1 .. 64 => '0'));
         Overlay.Prepare (Stage, Input, "owner_fixture", Source, Expected, Subject);
         Overlay.Verify (Stage);
         Saved := To_Unbounded_String (Overlay.Path (Stage));
         declare
            File : constant String := To_String (Saved) & "/../project/src/hello.adb";
         begin
            pragma Assert (Files.Read_Raw_File (File) = Files.Read_Raw_File (Replacement));
            pragma Assert (Files.Read_Raw_File (File) /= Original);
            Files.Write_Raw_File (File, Original);
            begin
               Overlay.Verify (Stage);
               raise Program_Error with "tampered overlay accepted";
            exception
               when G.Unavailable => null;
            end;
         end;
         Overlay.Cleanup (Stage);
         pragma Assert (not Ada.Directories.Exists (To_String (Saved)));
         Files.Write_Raw_File (Consumer & "/changed", "drift");
         Deny (Source, Expected);
         Ada.Directories.Delete_File (Consumer & "/changed");
      end;
      pragma Assert (G.AQ.Current (Input) and then Files.Read_Raw_File (Project & "/src/hello.adb") = Original
                     and then Files.Read_Raw_File (Project & "/alire.toml") = Manifest);
      Ada.Text_IO.Put_Line ("verified native candidate overlay, isolation, drift and cleanup PASS");
   end Check_Overlay;

   procedure Execute_Candidate is
      Arguments : P.String_Vectors.Vector;
      Subject : Ada_Quality.Candidate_Sources.View;
      Request : AO.Assessment_Request;
      Worker : AO.Worker_Id;
      Snapshot : ASO.Snapshot;
      Value : Ada_Quality.Types.Assessment;
   begin
      Arguments.Append (To_Unbounded_String ("execute"));
      Arguments.Append (To_Unbounded_String (Project));
      Arguments.Append (To_Unbounded_String (To_String (Publication.Published.Tasks.First_Element.Harness_Id)));
      Arguments.Append (To_Unbounded_String (Replacement));
      C.Decode (Native (Arguments), Candidate, Result);
      Must ("read actual exported scripted candidate");
      Subject := Ada_Quality.Candidate_Sources.Resolve
        (Project, To_String (Candidate.Candidate_Id), Ada.Command_Line.Argument (2));
      Check_Overlay (Subject);
      pragma Assert (AO.Parse_Operation_Id ("owner-component:candidate", Request.Operation));
      pragma Assert (AO.Parse_Worker_Id ("owner-component", Worker));
      Ada_Quality.Storage.Open (Quality_Store, Quality, Create_If_Missing => False);
      Request.Database_Identity := To_Unbounded_String (ASO.Database_Identity (Quality_Store));
      Request.Project := AO.Project_Id (Project_Id);
      Request.Project_Path := To_Unbounded_String (Project);
      Request.Scope := AO.Candidate_Source;
      Request.Scope_Identity := Candidate.Candidate_Id;
      Request.Candidate_Manifest := Ada_Quality.Candidate_Sources.Manifest (Subject);
      Request.Source_Fingerprint := To_Unbounded_String (Ada_Quality.Candidate_Sources.Fingerprint (Subject));
      Request.Policy_Fingerprint := To_Unbounded_String (Ada_Quality.Policy.Fingerprint (Policy));
      Request.Toolchain_Fingerprint := To_Unbounded_String (Ada_Quality.Checks.Current_Toolchain_Fingerprint (Project));
      Request.Dependency_Fingerprint :=
        To_Unbounded_String (Ada_Quality.Operation_Inputs.Dependencies (Project, Subject));
      Request.Profile_Fingerprint :=
        To_Unbounded_String (Ada_Quality.Operation_Inputs.Candidate_Profile (Policy, Subject));
      Request.Attempt_Identity := To_Unbounded_String ("explicit-scripted-owner-component");
      Snapshot := ASO.Prepare_Candidate (Quality_Store, Request);
      pragma Assert (Snapshot.Run_Id > 0);
      Snapshot := ASO.Claim (Quality_Store, Request.Operation, Worker);
      Value := Ada_Quality.Checks.Assess_Candidate (Project_Id, Subject, Policy);
      Value.Id := Snapshot.Run_Id;
      pragma Assert (Value.Project_Path = Request.Project_Path, "candidate project path differs");
      pragma Assert (Value.Source_Fingerprint = Request.Source_Fingerprint, "candidate source fingerprint differs");
      pragma Assert (Value.Policy_Fingerprint = Request.Policy_Fingerprint, "candidate policy fingerprint differs");
      pragma Assert (Value.Toolchain_Fingerprint = Request.Toolchain_Fingerprint,
                     "candidate toolchain differs: actual=" & To_String (Value.Toolchain_Fingerprint)
                     & " requested=" & To_String (Request.Toolchain_Fingerprint));
      Snapshot := ASO.Publish (Quality_Store, Request.Operation, Worker, Snapshot.Fence, Value);
      Candidate.Manifest_Digest := To_Unbounded_String (AO.Image (Request.Candidate_Manifest));
      Candidate.Request_Digest := To_Unbounded_String (AO.Image (AO.Digest (Request)));
      Candidate.Candidate_Source := Request.Source_Fingerprint;
      Candidate.Assessment_Run := Snapshot.Run_Id;
      Ada_Quality.Storage.Close (Quality_Store);
      Ada.Text_IO.Put_Line ("actual isolated candidate assessed");
   end Execute_Candidate;

   procedure Retain_Candidate
     (Database_Id : Unbounded_String := Quality_Identity; Suffix : String := "") is
      Key : constant Quality_Manager.Identities.Project_Key :=
        (Database_Id, Project_Id, To_Unbounded_String (Project));
      Resource : constant String := "project-execution:" & Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Key.Quality_Database_Id)),
          Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Project_Id)),
          Quality_Manager.Identities.Text_Value (Project)]);
      Measured : constant C.Evidence := Candidate;
      procedure Advance (From, Target : Work_State) is
      begin
         S.Advance_Candidate (Store, Candidate, From, Target, Generation, "owner-fixture", Fence, Now,
                              "explicit scripted owner component fixture", Result);
         Must ("retain " & Target'Image);
         Generation := Generation + 1;
      end Advance;
   begin
      Generation := 1;
      Fence := 0;
      Work :=
        (Work_Id => To_Unbounded_String ("work:owner-component" & Suffix),
         Global_Remediation => To_Unbounded_String ("rem:owner" & Suffix),
         Project => Key, Origin => Maintenance, Finding_Identities => To_Unbounded_String ("fixture-finding"),
         Baseline_Assessment_Run => Baseline, Improve_Plan_Id => Plan.Plan_Id, Improve_Revision => Plan.Revision,
         Improve_Task_Id => Task_Id, Improve_Content_SHA256 => To_Unbounded_String
           (Improve.Model.Plan_Content_Fingerprint (Plan)), Planned_Source_Fingerprint => Plan.Baseline.Source_Id,
         Owner_Source_Binding => To_Unbounded_String (Quality_Manager.Source_Bindings.Encode
           ((Binding.Quality_Source, Binding.Working_Source, Binding.Native_Source,
             Binding.Native_Project, Binding.Native_Policy))),
         Effective_Policy_Digest => Plan.Baseline.Policy_Id, State => Executing, others => <>);
      Work.Protection_Policy_Digest := Quality_Manager.Protection.Effective_Policy
        (Quality_Manager.Policies.Initial_Maximum, Quality_Manager.Policies.Initial_Maximum).Digest;
      Dispatch :=
        (Dispatch_Id => To_Unbounded_String ("dispatch:owner" & Suffix), Work_Id => Work.Work_Id,
         Logical_Remediation => Work.Global_Remediation, Improve_Task => (Plan.Plan_Id, Plan.Revision, Task_Id),
         Native_Task_Id => Candidate.Native.Task_Id, Authorization_Id => To_Unbounded_String ("fixture-approval"),
         State => Published, Active => True);
      S.Open (Store, Coordinator, True, Result);
      Must ("open component coordinator");
      S.Records.Save (Store, Work, Result);
      Must ("save exact bound work");
      S.Records.Save (Store, Dispatch, Result);
      Must ("save exact published mapping");
      S.Read (Store, To_String (Work.Work_Id), Row, Result);
      Must ("read retained work");
      Candidate := (Work_Id => Work.Work_Id, Work_Digest => To_Unbounded_String
                      (C.Work_Digest (To_String (Row.Payload))), Native => Measured.Native, others => <>);
      S.Acquire_Exclusive_Lease (Store, Resource, "owner-fixture", Now, Now + 3_600, Fence, Result);
      Must ("acquire actual component fence");
      Advance (Executing, Awaiting_Candidate);
      Candidate.Candidate_Id := Measured.Candidate_Id;
      Candidate.Manifest_Digest := Measured.Manifest_Digest;
      Candidate.Request_Digest := Measured.Request_Digest;
      Candidate.Candidate_Source := Measured.Candidate_Source;
      Advance (Awaiting_Candidate, Candidate_Assessing);
      Candidate.Assessment_Run := Measured.Assessment_Run;
      Advance (Candidate_Assessing, Candidate_Verifying);
      S.Close (Store, Result);
      Must ("close coordinator before owner observation");
   end Retain_Candidate;

   function Database_Snapshot return String is
     (GNAT.SHA256.Digest (Project_Tools.Files.Read_Raw_File (Coordinator))
      & GNAT.SHA256.Digest (Project_Tools.Files.Read_Raw_File (Quality))
      & GNAT.SHA256.Digest (Project_Tools.Files.Read_Raw_File (State))
      & Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Directories.Modification_Time (Coordinator))'Image
      & Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Directories.Modification_Time (Quality))'Image
      & Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Directories.Modification_Time (State))'Image);

   procedure Observe
     (Label : String; Passes : Boolean; Work_Key : String := To_String (Work.Work_Id);
      Quality_Path : String := Quality; State_Path : String := State;
      Native_Runner : String := Ada.Command_Line.Argument (2);
      Inventory_Executable : String := Ada.Command_Line.Argument (3);
      Inherited_Policy : Ada_Quality.Policy.Quality_Policy := Policy) is
      Before : constant String := Database_Snapshot;
   begin
      O.Inspect (Coordinator, Work_Key, State_Path, Quality_Path, Native_Runner, Inventory_Executable,
                 Inherited_Policy, Settings, Report, Result);
      pragma Assert ((Result.Kind = Quality_Manager.Results.Success) = Passes,
                     Label & ": " & Result.Kind'Image & " " & Quality_Manager.Results.Message (Result));
      pragma Assert (O.Is_Present (Report) = Passes);
      if not Passes then
         pragma Assert (O.Payload (Report) = "");
         for Gate in Q.Gate_Kind loop
            pragma Assert (O.Witness_Of (Report, Gate).State = Q.Missing_Evidence
                           and then O.Witness_Of (Report, Gate).Producer = Q.No_Producer);
         end loop;
      end if;
      pragma Assert (Database_Snapshot = Before, Label & " changed a database's bytes or modification time");
      Ada.Text_IO.Put_Line (Label & " PASS");
   end Observe;

   procedure Check_Substitutions is
      Different : Ada_Quality.Policy.Quality_Policy := Policy;
      Original : constant String := Project_Tools.Files.Read_Raw_File (Project & "/src/hello.adb");
   begin
      Observe ("exact observation replay", True);
      Observe ("unknown work", False, Work_Key => "work:absent");
      Observe ("missing quality database", False, Quality_Path => Root & "/missing-quality.db");
      Observe ("missing plan database", False, State_Path => Root & "/missing-improve.db");
      Observe ("unavailable native producer", False, Native_Runner => "/unavailable-native-producer");
      Observe ("failed inventory producer", False, Inventory_Executable => "/usr/bin/false");
      Different.Maximum_Complexity := Different.Maximum_Complexity + 1;
      Observe ("substituted inherited policy", False, Inherited_Policy => Different);
      Project_Tools.Files.Write_Raw_File (Project & "/src/hello.adb", Original & "-- drift" & LF);
      Observe ("original source drift", False);
      Project_Tools.Files.Write_Raw_File (Project & "/src/hello.adb", Original);
      Observe ("restored exact source", True);
      pragma Assert (not Ada.Directories.Exists (Root & "/missing-quality.db"));
      pragma Assert (not Ada.Directories.Exists (Root & "/missing-improve.db"));
   end Check_Substitutions;

   procedure Check_Database_Substitution is
      Original_Work : constant S.Schema.Work_Item := Work;
      Original_Candidate : constant C.Evidence := Candidate;
      Original_Generation : constant Interfaces.Unsigned_64 := Generation;
      Other_Path : constant String := Root & "/other-quality.db";
   begin
      Project_Tools.Files.Write_Raw_File (Other_Path, Project_Tools.Files.Read_Raw_File (Quality));
      Observe ("same UUID at a substituted database path", False, Quality_Path => Other_Path);
      Retain_Candidate (To_Unbounded_String ("00000000-0000-4000-8000-000000000001"), ":foreign-database");
      Observe ("substituted durable database UUID", False);
      pragma Assert (Ada.Strings.Fixed.Index (Quality_Manager.Results.Message (Result),
                     "durable database identity") > 0, "wrong UUID did not reach the durable identity guard");
      Work := Original_Work;
      Candidate := Original_Candidate;
      Generation := Original_Generation;
      Observe ("original path and durable UUID restored", True);
   end Check_Database_Substitution;

   procedure Check_Original_Mode is
      Known : Boolean;
      Original : constant Natural := Hostkit.Metadata.File_Permission_Bits (Project & "/src/hello.adb", Known);
      Refused : Boolean;
   begin
      pragma Assert (Known);
      pragma Assert (Hostkit.Metadata.Set_Permissions (Project & "/src/hello.adb", 8#751#));
      O.Inspect (Coordinator, To_String (Work.Work_Id), State, Quality, Ada.Command_Line.Argument (2),
                 Ada.Command_Line.Argument (3), Policy, Settings, Report, Result);
      Refused := Result.Kind /= Quality_Manager.Results.Success and then not O.Is_Present (Report);
      pragma Assert (Hostkit.Metadata.Set_Permissions (Project & "/src/hello.adb", Original));
      pragma Assert (Refused, "original executable-mask drift was certified as fresh");
      Ada.Text_IO.Put_Line ("original executable-mask drift PASS");
   end Check_Original_Mode;
   Saved_Candidate : C.Evidence;
   Saved_Fence : Interfaces.Unsigned_64;
   procedure Check_Downstream (Accepted : C.Evidence; Original_Fence : Interfaces.Unsigned_64) is separate;
   procedure Check_Protection is separate;
begin
   Prepare_Baseline;
   Prepare_Plan;
   Execute_Candidate;
   Retain_Candidate;
   pragma Assert (Quality_Identity /= Plan.Project.Database_Id,
                  "durable AQ UUID must differ from Improve database path");
   O.Inspect (Coordinator, To_String (Work.Work_Id), State, Quality, Ada.Command_Line.Argument (2),
              Ada.Command_Line.Argument (3), Policy, Settings, Report, Result);
   Must ("actual four owner observations");
   Saved_Candidate := O.Candidate_Of (Report);
   Saved_Fence := Fence;
   pragma Assert (O.Is_Present (Report));
   pragma Assert (O.Witness_Of (Report, Q.Freshness).State = Q.Satisfied);
   pragma Assert (O.Witness_Of (Report, Q.Scope).State = Q.Satisfied);
   pragma Assert (O.Witness_Of (Report, Q.Target).State = Q.Satisfied, "actual target was not remediated");
   pragma Assert (O.Witness_Of (Report, Q.Regression).State = Q.Satisfied,
                  "actual remediation introduced a regression");
   pragma Assert (O.Candidate_Of (Report).Target_Satisfied
                  and then C.Preserves (Candidate, O.Candidate_Of (Report)));
   for Gate in Q.Gate_Kind loop
      if Gate = Q.Native or else Gate = Q.Protection or else Gate = Q.Impact then
         pragma Assert (O.Witness_Of (Report, Gate).State = Q.Missing_Evidence
                        and then O.Witness_Of (Report, Gate).Producer = Q.No_Producer);
      end if;
   end loop;
   Check_Protection;
   Check_Substitutions;
   Check_Database_Substitution;
   Check_Original_Mode;
   Check_Downstream (Saved_Candidate, Saved_Fence);
   Ada.Text_IO.Put_Line ("actual owner candidate observations PASS; explicitly scripted agent, no production credit");
end Check_Owners;
