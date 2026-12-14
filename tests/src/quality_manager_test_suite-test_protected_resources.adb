with Ada.Containers;

separate (Quality_Manager_Test_Suite)
procedure Test_Protected_Resources (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package P renames Quality_Manager.Protection;
   package C renames Quality_Manager.Candidates;
   use Quality_Manager.Policies;
   use Quality_Manager.Results;
   use Quality_Manager.Model;
   use type Ada.Containers.Count_Type;
   Path : constant String := "/tmp/quality-manager-protection.database";
   Store : Quality_Manager.Storage.Store;
   Result : Operation_Result;
   Global, Local : Policy_Set := Initial_Maximum;
   Effective : Policy_Set := P.Effective_Policy (Global, Local);
   Baseline, Proposed, Changed : P.Inventory;
   Candidate, Other_Candidate : C.Evidence;
   Value, Prior : P.Decision;
   Grants : P.Approval_Ids := [others => Null_Unbounded_String];
   Work : Quality_Manager.Storage.Schema.Work_Item;
   Mapping : Quality_Manager.Storage.Schema.Dispatch;
   Approval, Other_Approval : Quality_Manager.Storage.Schema.Approval;
   Row : Quality_Manager.Storage.Stored_Entity;
   Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
   Fence : Interfaces.Unsigned_64 := 0;
   Rows_Before, Rows_After : Quality_Manager.Storage.Entity_Vectors.Vector;

   function Digest (Label : String) return Unbounded_String is
     (To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
       ([Quality_Manager.Identities.Text_Value (Label)])));

   function File_Data (Name : String; Label : String := "original") return P.File_Entry is
     ((To_Unbounded_String (Name), Digest (Label), 100, False, P.Regular_File, 0));

   procedure Assess (Expected : Result_Kind := Success) is
   begin
      P.Assess (Work, Candidate, Baseline, Proposed, Global, Local, Value, Result);
      Assert (Result.Kind = Expected and then not Value.Approved, "protection assessment: " & Message (Result));
   end Assess;

   procedure Decide (Expected : Result_Kind := Success; At_Time : Interfaces.Unsigned_64 := Now + 1_000) is
   begin
      P.Decide (Store, To_String (Work.Work_Id), Baseline, Proposed, Global, Local, Grants,
                At_Time, Value, Result);
      Assert (Result.Kind = Expected and then Value.Approved = (Expected = Success),
              "protection decision: " & Result.Kind'Image & " " & Message (Result));
   end Decide;

   procedure Check_Path (Name : String; Action : Action_Kind) is
   begin
      Baseline.Files.Clear;
      Baseline.Files.Append (File_Data (Name));
      Proposed.Files := Baseline.Files;
      Proposed.Files.Replace_Element (1, File_Data (Name, "changed"));
      Assess;
      Assert (Value.Changed_Files = 1 and then Value.Required (Action), "protect " & Name);
   end Check_Path;

   procedure Save_And_Reject (Name : String; Expected : Result_Kind := Authorization_Required) is
   begin
      Other_Approval.Approval_Id := To_Unbounded_String (Name);
      Quality_Manager.Storage.Records.Save (Store, Other_Approval, Result);
      Assert (Result.Kind = Success, "negative protected approval fixture persisted");
      Grants (Modify_Test_Integrity) := Other_Approval.Approval_Id;
      Decide (Expected);
      Other_Approval := Approval;
   end Save_And_Reject;

   procedure Advance (From, Target : Work_State; Generation : Interfaces.Unsigned_64) is
   begin
      Quality_Manager.Storage.Advance_Candidate
        (Store, Candidate, From, Target, Generation, "protection-owner", Fence, Now,
         "simulated independent owner evidence for protection component test", Result);
      Assert (Result.Kind = Success, "protection candidate fixture " & Target'Image & ": " & Message (Result));
   end Advance;

   procedure Check_Legacy_Digest is
      Legacy : P.Inventory;
   begin
      Legacy.Source_Identity := To_Unbounded_String ("legacy-source");
      Legacy.Manifest_Digest := To_Unbounded_String ([1 .. 64 => 'a']);
      Legacy.Files.Append
        (P.File_Entry'(Path => To_Unbounded_String ("src/legacy.adb"),
          SHA256 => To_Unbounded_String ([1 .. 64 => 'b']), Size => 7, others => <>));
      Assert (P.Inventory_Digest (Legacy) =
                "d4f3fd401b5dd15800ae82ddcd3580f98c04d6944fd055006daf90bcaa2c3146",
              "version-one inventory digest changed after exact-mode support");
   end Check_Legacy_Digest;

   procedure Check_Exact_Executable_Bits is
      Original_Baseline : constant P.Inventory := Baseline;
      Original_Proposed : constant P.Inventory := Proposed;
      Entry_Value : P.File_Entry := File_Data ("src/calc.adb");
      First_Digest, First_Request : Unbounded_String;
      type Modes is array (Positive range <>) of Natural;
   begin
      Baseline.Version := 2;
      Proposed.Version := 2;
      Entry_Value.Executable := True;
      Entry_Value.Executable_Bits := 8#111#;
      Baseline.Files.Clear;
      Baseline.Files.Append (Entry_Value);
      Proposed.Files := Baseline.Files;
      Assess;
      Assert (Value.Changed_Files = 0, "identical exact executable bits require no changing authority");
      First_Digest := To_Unbounded_String (P.Inventory_Digest (Proposed));
      First_Request := Value.Request_Digest;
      Entry_Value.Executable_Bits := 8#110#;
      Proposed.Files.Replace_Element (1, Entry_Value);
      Assess;
      Assert (Value.Changed_Files = 1 and then Value.Required (Modify_Native_Permissions)
              and then Value.Required (Review_Unknown_Change),
              "0751 to 0750 lost native permission protection because both modes are executable");
      Assert (First_Digest /= P.Inventory_Digest (Proposed) and then First_Request /= Value.Request_Digest,
              "exact executable bit changes did not bind inventory and approval subjects");
      First_Digest := To_Unbounded_String (P.Inventory_Digest (Proposed));
      First_Request := Value.Request_Digest;
      Entry_Value.Executable_Bits := 8#011#;
      Proposed.Files.Replace_Element (1, Entry_Value);
      Assess;
      Assert (Value.Required (Modify_Native_Permissions) and then First_Digest /= P.Inventory_Digest (Proposed)
              and then First_Request /= Value.Request_Digest, "another exact mask reused permission evidence");
      for Mode of Modes'[4, 8#600#, Natural'Last] loop
         Entry_Value.Executable_Bits := Mode;
         Proposed.Files.Replace_Element (1, Entry_Value);
         Assess (Integrity_Error);
      end loop;
      Entry_Value.Executable_Bits := 0;
      Proposed.Files.Replace_Element (1, Entry_Value);
      Assess (Integrity_Error);
      Entry_Value.Executable := False;
      Proposed.Files.Replace_Element (1, Entry_Value);
      Assess;
      Assert (Value.Required (Modify_Native_Permissions), "removing all executable bits lost permission protection");
      Entry_Value.Executable_Bits := 8#010#;
      Proposed.Files.Replace_Element (1, Entry_Value);
      Assess (Integrity_Error);
      Proposed := Original_Proposed;
      Assess (Incompatible_Contract);
      Proposed.Version := 1;
      Baseline.Version := 1;
      Assess (Integrity_Error);
      Baseline := Original_Baseline;
      Proposed := Original_Proposed;
   end Check_Exact_Executable_Bits;
   procedure Check_Observed_Preliminary is separate;
begin
   Work :=
     (Work_Id => To_Unbounded_String ("work:protection"), Global_Remediation => To_Unbounded_String ("rem:protection"),
      Project => (To_Unbounded_String ("database:protection"), 7, To_Unbounded_String ("/protection-project")),
      Origin => Maintenance, Finding_Identities => To_Unbounded_String ("finding:protection"),
      Improve_Plan_Id => To_Unbounded_String ("PLAN-001"), Improve_Revision => 1,
      Improve_Task_Id => To_Unbounded_String ("IMP-001"),
      Improve_Content_SHA256 => To_Unbounded_String ("plan-content-sha256-v2:" & To_String (Digest ("plan"))),
      Planned_Source_Fingerprint => To_Unbounded_String ("aq-original-source"),
      Owner_Source_Binding => Null_Unbounded_String,
      Source_Binding_Reference => Null_Unbounded_String,
      Effective_Policy_Digest => Effective.Digest, State => Executing, others => <>);
   Candidate :=
     (Work_Id => Work.Work_Id, Work_Digest => Digest ("work"),
      Native =>
        (Project_Id => To_Unbounded_String ("native-project"), Task_Id => To_Unbounded_String ("TASK-001"),
         Task_Revision => To_Unbounded_String ("revision-1"), Operation_Id => To_Unbounded_String ("native-operation"),
         Source_Fingerprint => To_Unbounded_String ("native-original-source"),
         Execution_Policy => To_Unbounded_String ("native-policy"), Generation => 1,
         Workspace_Id => To_Unbounded_String ("WS-001"), Invocation_Id => To_Unbounded_String ("INV-001")),
      Candidate_Id => Digest ("candidate"), Manifest_Digest => Digest ("manifest"),
      Request_Digest => Digest ("request"), Candidate_Source => To_Unbounded_String ("aq-candidate-source"),
      Assessment_Run => 2, others => <>);
   Baseline.Source_Identity := Work.Planned_Source_Fingerprint;
   Baseline.Manifest_Digest := Digest ("baseline-manifest");
   Proposed.Source_Identity := Candidate.Candidate_Source;
   Proposed.Manifest_Digest := Candidate.Manifest_Digest;
   Check_Path ("tests/test_calc.adb", Modify_Test_Integrity);
   Check_Path ("test/fixtures/input.json", Modify_Test_Integrity);
   Check_Path ("coverage.toml", Modify_Coverage_Controls);
   Check_Path ("quality_manager.gpr", Modify_Coverage_Controls);
   Assert (Value.Required (Modify_Dependency_Manifest) and then Value.Required (Modify_Release_Checks),
           "build controls retain overlapping protections");
   Check_Path ("config/default.toml", Modify_Quality_Policy);
   Check_Path ("tools/check_release.adb", Modify_Release_Checks);
   Check_Path ("src/calc.ads", Modify_Public_API);
   Check_Path ("alire.toml", Modify_Dependency_Manifest);
   Check_Path ("alire.lock", Modify_Dependency_Manifest);
   Check_Path (".model_runner/config/permissions.toml", Modify_Native_Permissions);
   Check_Path ("AGENTS.md", Modify_Native_Permissions);
   Check_Path (".codex/config.toml", Modify_Native_Permissions);
   Check_Path (".agents/rules.md", Modify_Native_Permissions);
   Check_Path ("workflow.toml", Modify_Native_Permissions);
   Check_Path (".github/actions/test.yml", Modify_Quality_Infrastructure);
   Check_Path ("schemas/evidence.json", Modify_Quality_Infrastructure);
   Check_Path ("security.toml", Modify_Security_Policy);
   Check_Path ("src/calc.adb", Review_Unknown_Change);
   Proposed.Files := Baseline.Files;
   Proposed.Files.Replace_Element (1, (To_Unbounded_String ("src/calc.adb"), Digest ("original"), 100,
                                       True, P.Regular_File, 0));
   Assess;
   Assert (Value.Required (Modify_Native_Permissions), "executable changes need permission authority");
   Check_Exact_Executable_Bits;
   Check_Legacy_Digest;
   Proposed.Files := Baseline.Files;
   Assess;
   Assert (Value.Changed_Files = 0 and then (for all Required of Value.Required => not Required),
           "unchanged protected bytes need no modifying authority");
   Prior := Value;
   Assert (P.Inventory_Digest (Baseline) /= P.Inventory_Digest (Proposed), "source domains remain bound separately");
   Global.Permissions := [others => Allowed];
   Local.Permissions := [others => Allowed];
   Effective := P.Effective_Policy (Global, Local);
   Assert (Effective.Permissions (Modify_Test_Integrity) = Human_Authorization,
           "operator maps cannot expand the fixed maximum");
   Assert (Effective.Digest /= Work.Effective_Policy_Digest, "actual permission maps bind even reused policy names");
   Assess (Stale_Evidence);
   Global := Initial_Maximum; Local := Global;
   Local.Permissions (Review_Unknown_Change) := Denied;
   Effective := P.Effective_Policy (Global, Local);
   Work.Effective_Policy_Digest := Effective.Digest;
   Proposed.Files.Replace_Element (1, File_Data ("src/calc.adb", "changed"));
   Assess (Authorization_Required);
   Local := Global;
   Work.Effective_Policy_Digest := P.Effective_Policy (Global, Local).Digest;
   Changed := Proposed;
   Proposed.Version := 3; Assess (Incompatible_Contract); Proposed := Changed;
   Proposed.Files.Clear; Assess (Not_Ready); Proposed := Changed;
   Proposed.Manifest_Digest := Digest ("substitution"); Assess (Stale_Evidence); Proposed := Changed;
   Proposed.Source_Identity := To_Unbounded_String ("substitution"); Assess (Stale_Evidence); Proposed := Changed;
   Proposed.Manifest_Digest := To_Unbounded_String ("not-a-digest"); Assess (Not_Ready); Proposed := Changed;
   Proposed.Files.Append (Proposed.Files.Element (1)); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element (1, File_Data ("../escape")); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element (1, File_Data ("/absolute")); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element (1, File_Data ("src//calc.adb")); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element (1, File_Data ("src/./calc.adb")); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element (1, File_Data (".git/config")); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element (1, File_Data ("src/calc.adb/")); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element (1, File_Data ("src/" & ASCII.LF)); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element (1, File_Data ("src\calc.adb")); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element (1, File_Data ("src:calc.adb")); Assess (Integrity_Error); Proposed := Changed;
   Proposed.Files.Replace_Element
     (1, (To_Unbounded_String ("src/link"), Digest ("link"), 5, False, P.Symbolic_Link, 0));
   Assess (Incompatible_Contract); Proposed := Changed;
   Proposed.Files.Replace_Element
     (1, (To_Unbounded_String ("src/fifo"), Digest ("fifo"), 0, False, P.Unsupported_File, 0));
   Assess (Incompatible_Contract); Proposed := Changed;
   Proposed.Files.Replace_Element (1, (To_Unbounded_String ("src/calc.adb"), To_Unbounded_String ("bad"),
                                       100, False, P.Regular_File, 0));
   Assess (Integrity_Error); Proposed := Changed;
   for Index in 1 .. P.Maximum_Files loop Proposed.Files.Append (File_Data ("bounded")); end loop;
   Assess (Resource_Limit); Proposed := Changed;
   Proposed.Files.Append (File_Data ("tests/added_test.adb", "new"));
   Assess;
   Assert (Value.Required (Modify_Test_Integrity) and then Value.Changed_Files = 2,
           "added tests retain protection alongside unknown implementation changes");
   Proposed := Changed;
   Other_Candidate := Candidate;
   Candidate.Version := 2; Assess (Incompatible_Contract); Candidate := Other_Candidate;
   Baseline.Files.Clear;
   Baseline.Files.Append (File_Data ("src/calc.adb"));
   Baseline.Files.Append (File_Data ("tests/test_calc.adb"));
   Proposed.Files.Clear;
   Proposed.Files.Append (Baseline.Files (1));
   Assess;
   Assert (Value.Required (Modify_Test_Integrity) and then Value.Changed_Files = 1, "test deletion is protected");
   Prior := Value;
   Other_Candidate := Candidate;
   Candidate.Native.Generation := 2;
   Assess;
   Assert (Value.Request_Digest /= Prior.Request_Digest, "execution generation substitution changes approval subject");
   Candidate := Other_Candidate;
   if Ada.Directories.Exists (Path) then Ada.Directories.Delete_File (Path); end if;
   Quality_Manager.Storage.Open (Store, Path, True, Result);
   Assert (Result.Kind = Success, "protection store created");
   Quality_Manager.Storage.Records.Save (Store, Work, Result);
   Assert (Result.Kind = Success, "protection work persisted");
   Mapping :=
     (Dispatch_Id => To_Unbounded_String ("dispatch:protection"), Work_Id => Work.Work_Id,
      Logical_Remediation => Work.Global_Remediation, Improve_Task => (Work.Improve_Plan_Id, 1, Work.Improve_Task_Id),
      Native_Task_Id => Candidate.Native.Task_Id, Authorization_Id => To_Unbounded_String ("publication-approval"),
      others => <>);
   Quality_Manager.Storage.Records.Save (Store, Mapping, Result);
   Assert (Result.Kind = Success, "protection dispatch persisted");
   Quality_Manager.Storage.Read (Store, To_String (Work.Work_Id), Row, Result);
   Assert (Result.Kind = Success, "immutable work payload read");
   Candidate.Work_Digest := To_Unbounded_String (C.Work_Digest (To_String (Row.Payload)));
   Quality_Manager.Storage.Acquire_Exclusive_Lease
     (Store, "project-execution:" & Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Work.Project.Quality_Database_Id)),
          Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Work.Project.Quality_Project_Id)),
          Quality_Manager.Identities.Text_Value (To_String (Work.Project.Canonical_Path))]),
      "protection-owner", Now, Now + 3_600, Fence, Result);
   Assert (Result.Kind = Success, "candidate fixture fenced");
   Advance (Executing, Awaiting_Candidate, 1);
   Advance (Awaiting_Candidate, Candidate_Assessing, 2);
   Advance (Candidate_Assessing, Candidate_Verifying, 3);
   Decide (Authorization_Required);
   Approval :=
     (Approval_Id => To_Unbounded_String ("protection-grant"), Project => Work.Project,
      Plan_Id => Work.Improve_Plan_Id, Plan_Revision => 1, Content_Digest => Value.Request_Digest,
      Authorized_Action => To_Unbounded_String (P.Action_Name (Modify_Test_Integrity)),
      Policy_Digest => Value.Policy_Digest, Approver => To_Unbounded_String ("operator"),
      Created_At => Now, Expires_At => Now + 2_000);
   Quality_Manager.Storage.Records.Save (Store, Approval, Result);
   Assert (Result.Kind = Success, "exact operator decision persisted");
   Grants (Modify_Test_Integrity) := Approval.Approval_Id;
   Decide;
   Prior := Value;
   Check_Observed_Preliminary;
   declare
      Original : constant P.Inventory := Proposed;
      Extra_Grant : Quality_Manager.Storage.Schema.Approval := Approval;
      Coverage_Grant : Unbounded_String;
   begin
      Proposed.Files.Insert (1, File_Data ("project.gpr", "new-build-controls"));
      Assess;
      for Action in Action_Kind loop
         if Value.Required (Action) then
            Extra_Grant.Approval_Id := To_Unbounded_String ("overlapping-" & Action'Image);
            Extra_Grant.Content_Digest := Value.Request_Digest;
            Extra_Grant.Authorized_Action := To_Unbounded_String (P.Action_Name (Action));
            Quality_Manager.Storage.Records.Save (Store, Extra_Grant, Result);
            Assert (Result.Kind = Success, "separate exact overlapping permission persisted");
            Grants (Action) := Extra_Grant.Approval_Id;
         end if;
      end loop;
      Decide;
      Coverage_Grant := Grants (Modify_Coverage_Controls);
      Grants (Modify_Coverage_Controls) := Null_Unbounded_String;
      Decide (Authorization_Required);
      Grants (Modify_Coverage_Controls) := Coverage_Grant;
      Decide;
      Proposed := Original;
      Grants := [others => Null_Unbounded_String];
      Grants (Modify_Test_Integrity) := Approval.Approval_Id;
   end;
   Decide (Authorization_Required, Now + 2_000);
   Changed := Proposed;
   Proposed.Files := Baseline.Files;
   Grants (Modify_Test_Integrity) := Null_Unbounded_String;
   Decide;
   Assert (Value.Valid_Until = 0 and then Value.Changed_Files = 0, "unchanged inventory needs no modifying approval");
   Proposed := Changed;
   Grants (Modify_Test_Integrity) := Approval.Approval_Id;
   Other_Approval := Approval;
   Other_Approval.Authorized_Action := To_Unbounded_String ("publish"); Save_And_Reject ("publish-cannot-delete");
   Other_Approval.Plan_Revision := 2; Save_And_Reject ("wrong-revision");
   Other_Approval.Content_Digest := Digest ("other-candidate"); Save_And_Reject ("wrong-content");
   Other_Approval.Policy_Digest := Digest ("other-policy"); Save_And_Reject ("wrong-policy");
   Other_Approval.Project.Quality_Project_Id := 8; Save_And_Reject ("wrong-project");
   Other_Approval.Expires_At := 0; Save_And_Reject ("unbounded-grant");
   Other_Approval.Created_At := Now + 4_000; Save_And_Reject ("future-grant");
   Other_Approval.Expires_At := Now - 1; Save_And_Reject ("expired-grant");
   P.Decide (Store, To_String (Work.Work_Id), Baseline, Proposed, Global, Local, Grants,
             Now - 3_600, Value, Result);
   Assert (Result.Kind = Authorization_Required and then not Value.Approved,
           "backdated caller clock cannot revive expired protected authority");
   Other_Approval.Approver := Null_Unbounded_String; Save_And_Reject ("anonymous-grant", Integrity_Error);
   Other_Approval.Approver := To_Unbounded_String ("   "); Save_And_Reject ("blank-approver");
   Grants (Modify_Test_Integrity) := To_Unbounded_String ("missing-grant"); Decide (Not_Found);
   Grants (Modify_Test_Integrity) := Approval.Approval_Id;
   Grants (Publish_Release) := Approval.Approval_Id; Decide (Invalid_Request);
   Grants (Publish_Release) := Null_Unbounded_String;
   Quality_Manager.Storage.List (Store, Quality_Manager.Storage.Event_Record, Rows_Before, 10_000, Result);
   Assert (Result.Kind = Success, "history before read-only decision captured");
   Decide;
   Assert (Value.Evidence_Digest = Prior.Evidence_Digest, "same exact request and grants replay deterministically");
   Quality_Manager.Storage.Close (Store, Result);
   Assert (Result.Kind = Success, "store closed for recovery");
   Quality_Manager.Storage.Open (Store, Path, True, Result);
   Assert (Result.Kind = Success, "store reopened for recovery");
   Decide;
   Assert (Value.Evidence_Digest = Prior.Evidence_Digest, "reopened store preserves exact protected decision");
   Quality_Manager.Storage.List (Store, Quality_Manager.Storage.Event_Record, Rows_After, 10_000, Result);
   Assert (Result.Kind = Success and then Rows_Before.Length = Rows_After.Length, "read-only decision adds no events");
   declare
      Original_Baseline : constant P.Inventory := Baseline;
      Original_Proposed : constant P.Inventory := Proposed;
      Original_Grants : constant P.Approval_Ids := Grants;
      Exact_Grant : Quality_Manager.Storage.Schema.Approval := Approval;
      Entry_Value : P.File_Entry := File_Data ("src/calc.adb");
      Exact_Decision : P.Decision;
   begin
      Baseline.Version := 2;
      Proposed.Version := 2;
      Entry_Value.Executable := True;
      Entry_Value.Executable_Bits := 8#111#;
      Baseline.Files.Clear;
      Baseline.Files.Append (Entry_Value);
      Entry_Value.Executable_Bits := 8#110#;
      Proposed.Files.Clear;
      Proposed.Files.Append (Entry_Value);
      Grants := [others => Null_Unbounded_String];
      Decide (Authorization_Required);
      for Action in Action_Kind loop
         if Value.Required (Action) then
            Exact_Grant.Approval_Id := To_Unbounded_String ("exact-bits-" & Action'Image);
            Exact_Grant.Content_Digest := Value.Request_Digest;
            Exact_Grant.Authorized_Action := To_Unbounded_String (P.Action_Name (Action));
            Quality_Manager.Storage.Records.Save (Store, Exact_Grant, Result);
            Assert (Result.Kind = Success, "exact mask grant persisted");
            Grants (Action) := Exact_Grant.Approval_Id;
         end if;
      end loop;
      Decide;
      Exact_Decision := Value;
      Entry_Value.Executable_Bits := 8#011#;
      Proposed.Files.Replace_Element (1, Entry_Value);
      Decide (Authorization_Required);
      Entry_Value.Executable_Bits := 8#110#;
      Proposed.Files.Replace_Element (1, Entry_Value);
      Quality_Manager.Storage.Close (Store, Result);
      Assert (Result.Kind = Success, "exact mask store closed");
      Quality_Manager.Storage.Open (Store, Path, True, Result);
      Assert (Result.Kind = Success, "exact mask store reopened");
      Decide;
      Assert (Value.Evidence_Digest = Exact_Decision.Evidence_Digest,
              "reopen changed exact executable-mask authority");
      Baseline := Original_Baseline;
      Proposed := Original_Proposed;
      Grants := Original_Grants;
   end;
   Quality_Manager.Storage.Put
     (Store, (Kind => Quality_Manager.Storage.Event_Record,
              Entity_Key => To_Unbounded_String ("approval-rejection:" & To_String (Approval.Approval_Id)),
              State => To_Unbounded_String (Cancelled'Image), Payload => To_Unbounded_String ("operator rejection"),
              Terminal => True, Generation => 1, others => <>), Result);
   Assert (Result.Kind = Success, "append-only operator rejection persisted");
   Decide (Authorization_Required);
   P.Decide (Store, "missing-work", Baseline, Proposed, Global, Local, Grants, Now, Value, Result);
   Assert (Result.Kind = Not_Found and then not Value.Approved, "missing candidate evidence cannot approve");
   Quality_Manager.Storage.Close (Store, Result);
   Assert (Result.Kind = Success, "protection store closed");
   Ada.Directories.Delete_File (Path);
end Test_Protected_Resources;
