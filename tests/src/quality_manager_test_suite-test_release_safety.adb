with QM_Storage_Faults;

separate (Quality_Manager_Test_Suite)
procedure Test_Release_Safety (Item : in out Fixture) is
   pragma Unreferenced (Item);
   Workspace : Unbounded_String;
   Store : aliased Quality_Manager.Storage.Store;
   Context : Quality_Manager.Releases.Context;
   Result : Quality_Manager.Results.Operation_Result;
   Checks : Quality_Manager.Releases.Check_Results;
   Candidate, Release_Candidate, Release_Id : Unbounded_String;
   Inventory : Quality_Manager.Release_Policy.Inventory;
   Fixture_Root : constant String :=
     (if Ada.Directories.Exists (Ada.Directories.Current_Directory & "/fixtures/release_project")
      then Ada.Directories.Current_Directory & "/fixtures/release_project"
      else Ada.Directories.Current_Directory & "/tests/fixtures/release_project");
   Tool : constant String := Ada.Directories.Full_Name
     (if Ada.Directories.Exists (Ada.Directories.Current_Directory & "/bin/qm_adapter_fixture")
      then Ada.Directories.Current_Directory & "/bin/qm_adapter_fixture"
      else Ada.Directories.Current_Directory & "/tests/bin/qm_adapter_fixture");
   type Text_Array is array (Positive range <>) of Unbounded_String;
   Predicted : constant String := "/tmp/quality-manager-release-600-a";
   Created_Predicted : Boolean := False;
   Valid_Report : constant String :=
     "{""progress"":""PROGRESS_PROOF"",""stop_reason"":""STOP_REASON_NONE""," &
     """pragma_assume"":[],""skip_flow_proof"":[],""skip_proof"":[]," &
     """entities"":{"" 1"":{""name"":""Fixture"",""sloc"":[" &
     "{""file"":""quality_manager_release_fixture.adb""}]}}," &
     """spark"":{"" 1"":""all""},""flow"":[],""proof"":[{""severity"":""info""," &
     """rule"":""VC_OVERFLOW_CHECK"",""how_proved"":""prover""," &
     """file"":""quality_manager_release_fixture.adb""}]}";

   function Replaced (Text, From, Value : String) return String is
      Position : constant Natural := Ada.Strings.Fixed.Index (Text, From);
   begin
      Assert (Position > 0, "replacement token exists in fixture");
      return Text (Text'First .. Position - 1) & Value & Text (Position + From'Length .. Text'Last);
   end Replaced;

   function Root return String is (To_String (Workspace) & "/tree");
   function Path (Name : String) return String is (Root & "/" & Name);
   procedure Write (Name, Text : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path (Name));
      Ada.Text_IO.Put (File, Text);
      Ada.Text_IO.Close (File);
   end Write;

   procedure Git (Arguments : Text_Array; Output : out Unbounded_String) is
      Request : Quality_Manager.Integrations.Processes.Request;
      Response : Quality_Manager.Integrations.Processes.Execution_Result;
   begin
      Request.Executable := To_Unbounded_String ("/usr/bin/git");
      Request.Working_Directory := To_Unbounded_String (Root);
      Request.Timeout_Seconds := 30;
      for Arg of Arguments loop Request.Arguments.Append (Arg); end loop;
      Quality_Manager.Integrations.Processes.Execute (Request, Response);
      Assert (Response.Started and then Response.Exit_Status = 0,
              "real Git fixture command succeeds: " & To_String (Arguments (1))
              & " started=" & Response.Started'Image & " cancelled=" & Response.Cancelled'Image
              & " exit=" & Response.Exit_Status'Image & " " & To_String (Response.Error_Output)
              & To_String (Response.Standard_Output));
      Output := To_Unbounded_String
        (Ada.Strings.Fixed.Trim (To_String (Response.Standard_Output), Ada.Strings.Both));
      if Length (Output) > 0 and then Element (Output, Length (Output)) = ASCII.LF then
         Delete (Output, Length (Output), Length (Output));
      end if;
   end Git;

   procedure Check (Operation : Quality_Manager.Identities.Operation_Id; Proof : Boolean := False) is
   begin
      Quality_Manager.Releases.Run_Local_Checks_With_Tools
        (Context, Operation, Root, To_String (Candidate), "source", "config", 9_000, Proof,
         Tool, "/usr/bin/git", Checks, Result);
   end Check;

   procedure Commit is
      Output : Unbounded_String;
   begin
      Git ([To_Unbounded_String ("status"), To_Unbounded_String ("--porcelain"),
            To_Unbounded_String ("--untracked-files=all")], Output);
      if Length (Output) > 0 then
         Git ([To_Unbounded_String ("add"), To_Unbounded_String ("--all")], Output);
         Git ([To_Unbounded_String ("-c"), To_Unbounded_String ("user.name=Release Test"),
               To_Unbounded_String ("-c"), To_Unbounded_String ("user.email=release@example.invalid"),
               To_Unbounded_String ("-c"), To_Unbounded_String ("commit.gpgsign=false"),
               To_Unbounded_String ("commit"), To_Unbounded_String ("--quiet"),
               To_Unbounded_String ("-m"), To_Unbounded_String ("Release fixture")], Output);
      end if;
      Git ([To_Unbounded_String ("rev-parse"), To_Unbounded_String ("HEAD")], Candidate);
   end Commit;

   procedure Check_Lease (Lose_Ownership : Boolean) is
      Quality : Quality_Manager.Integrations.Quality.Adapter;
      Planner : Quality_Manager.Integrations.Improve.Adapter;
      Runner : Quality_Manager.Integrations.Runner.Adapter;
      Queue : aliased Quality_Manager.Scheduler.Scheduler_Type;
      Maintenance_Item : Quality_Manager.Maintenance.Context;
      Decision : Quality_Manager.Releases.Qualification_Decision;
      Identity : Unbounded_String;
      Generation : Interfaces.Unsigned_64 := 0;
      Log_Path : constant String := To_String (Workspace) & "/lease-build.log";
      Owner : constant String := (if Lose_Ownership then "release-lease-loss" else "release-lease-live");
      Rival_Result : Quality_Manager.Results.Operation_Result;
      --  Shorter than the two builds of four seconds, so that only a renewal
      --  keeps it, and long enough that a busy machine renews it in time.
      Lease_Seconds : constant := 5;
      Value : Quality_Manager.Storage.Stored_Entity;

      function Now return Interfaces.Unsigned_64 is
        (Interfaces.Unsigned_64 (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));

      task Rival is
         entry Start;
         entry Finish (Outcome : out Quality_Manager.Results.Operation_Result);
      end Rival;
      task body Rival is
         Status : Quality_Manager.Results.Operation_Result;
         Rival_Generation : Interfaces.Unsigned_64 := 0;
      begin
         select
            accept Start;
         or
            terminate;
         end select;
         for Retry in 1 .. 200 loop
            exit when Ada.Directories.Exists (Log_Path);
            delay 0.05;
         end loop;
         if Ada.Directories.Exists (Log_Path) then
            delay (if Lose_Ownership then 0.25 else Duration (Lease_Seconds + 1));
            if Lose_Ownership then
               Quality_Manager.Storage.Acquire_Lease
                 (Store, "active-coordinator", "competing-owner", Generation, Generation + 1, Now + 30, Status);
            else
               Quality_Manager.Storage.Acquire_Exclusive_Lease
                 (Store, "active-coordinator", "competing-owner", Now, Now + 2, Rival_Generation, Status);
            end if;
         else
            Status := Quality_Manager.Results.Make_Result (Quality_Manager.Results.Not_Ready, "slow build absent");
         end if;
         select
            accept Finish (Outcome : out Quality_Manager.Results.Operation_Result) do Outcome := Status; end Finish;
         or
            terminate;
         end select;
      end Rival;
   begin
      Write ("qm_release_slow.fixture", Log_Path);
      Commit;
      Quality_Manager.Integrations.Quality.Initialize (Quality, Tool, "release-quality.db", Root);
      Quality_Manager.Integrations.Improve.Initialize (Planner, Tool, "improve.toml", "quality.db", "improve.db");
      Quality_Manager.Integrations.Runner.Initialize (Runner, Tool);
      Quality_Manager.Scheduler.Initialize (Queue);
      Quality_Manager.Scheduler.Configure (Queue, Store'Unchecked_Access, 1, 1);
      Quality_Manager.Maintenance.Initialize
        (Maintenance_Item, Store'Unchecked_Access, Queue'Unchecked_Access, Quality, Planner, Runner);
      Quality_Manager.Releases.Create
        (Context, (To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000"),
                   7, To_Unbounded_String (Root)),
         To_String (Candidate), "candidate-source", "policy", "toolchain", Owner, Identity, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "slow release candidate persisted");
      Quality_Manager.Storage.Acquire_Exclusive_Lease
        (Store, "active-coordinator", Owner, Now, Now + Lease_Seconds, Generation, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "short release lease acquired");
      Rival.Start;
      Quality_Manager.Releases.Qualify_With_Remediation
        (Context, Maintenance_Item, Quality, To_String (Identity), Tool, "/usr/bin/git", 1, Decision, Result,
         Lease_Owner => Owner, Lease_Generation => Generation, Lease_Seconds => Lease_Seconds);
      Rival.Finish (Rival_Result);
      if Lose_Ownership then
         Assert (Rival_Result.Kind = Quality_Manager.Results.Success, "fault injection replaces fencing generation: "
                 & Rival_Result.Kind'Image & " " & Quality_Manager.Results.Message (Rival_Result)
                 & "; release=" & Result.Kind'Image & " " & Quality_Manager.Results.Message (Result));
         Assert (Result.Kind = Quality_Manager.Results.Interrupted and then not Decision.Qualified,
                 "lease loss cancels the running release and prevents qualification: "
                 & Quality_Manager.Results.Message (Result));
         Assert (Quality_Manager.Release_Policy.Read_Regular_File (Log_Path) = "build started" & ASCII.LF,
                 "a stale owner never launches the second build");
         Quality_Manager.Storage.Read
           (Store, "release-attempt:" & To_String (Identity) & ":1:1:result", Value, Result);
         Assert (Result.Kind = Quality_Manager.Results.Not_Found,
                 "interrupted release retains its active attempt for reconciliation");
         Quality_Manager.Storage.Renew_Exclusive_Lease
           (Store, "active-coordinator", Owner, Generation, Now, Now + 2, Result);
         Assert (Result.Kind = Quality_Manager.Results.Authorization_Required, "stale generation cannot renew");
         Quality_Manager.Storage.Release_Lease
           (Store, "active-coordinator", "competing-owner", Generation + 1, Result);
      else
         Assert (Rival_Result.Kind = Quality_Manager.Results.Authorization_Required,
                 "competing coordinator cannot acquire a lease during slow qualification: "
                 & Rival_Result.Kind'Image & " " & Quality_Manager.Results.Message (Rival_Result)
                 & "; release=" & Result.Kind'Image & " " & Quality_Manager.Results.Message (Result));
         Assert (Result.Kind = Quality_Manager.Results.Success and then Decision.Qualified,
                 "heartbeat retains ownership across both builds beyond the initial lease: "
                 & Quality_Manager.Results.Message (Result));
         Quality_Manager.Storage.Read (Store, "lease:active-coordinator", Value, Result);
         Assert (Value.Generation = Generation, "renewal preserves the ownership fencing epoch");
         Quality_Manager.Storage.Release_Lease (Store, "active-coordinator", Owner, Generation, Result);
      end if;
      Assert (Result.Kind = Quality_Manager.Results.Success, "current owner releases the short lease");
      Quality_Manager.Scheduler.Shutdown (Queue);
      Ada.Directories.Delete_File (Log_Path);
      Ada.Directories.Delete_File (Path ("qm_release_slow.fixture"));
      Commit;
   end Check_Lease;

   procedure Cleanup is
      Local : Quality_Manager.Results.Operation_Result;
      Deleted : Hostkit.FS.Delete_Tree_Outcome;
      use type Hostkit.FS.Delete_Tree_Outcome;
   begin
      Quality_Manager.Storage.Close (Store, Local);
      if Length (Workspace) > 0 then
         Quality_Manager.Reproducibility.Remove_Workspace (To_String (Workspace), 902, Local);
      end if;
      if Created_Predicted then
         Deleted := Hostkit.FS.Delete_Tree_No_Follow (Predicted);
         Assert (Deleted = Hostkit.FS.Tree_Deleted, "test-owned collision directory removed");
      end if;
   end Cleanup;
begin
   Quality_Manager.Reproducibility.Prepare_Clean_Workspace
     (Fixture_Root, 902, Workspace, Result, Copy_Source => False);
   Assert (Result.Kind = Quality_Manager.Results.Success, "private safety workspace created");
   Ada.Directories.Create_Directory (Root);
   Ada.Directories.Create_Directory (Path ("src"));
   for Name of Text_Array'
     (To_Unbounded_String ("alire.toml"), To_Unbounded_String ("quality_manager_release_fixture.gpr"),
      To_Unbounded_String ("quality-manager-release.json"),
      To_Unbounded_String ("src/quality_manager_release_fixture.adb"))
   loop
      Ada.Directories.Copy_File (Fixture_Root & "/" & To_String (Name), Path (To_String (Name)));
   end loop;
   declare
      Output : Unbounded_String;
   begin
      Git ([To_Unbounded_String ("init"), To_Unbounded_String ("--quiet")], Output);
   end;
   Write (".gitignore", "ignored.ads" & ASCII.LF);
   Commit;
   Quality_Manager.Storage.Open (Store, To_String (Workspace) & "/state.db", True, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "safety store created");
   Quality_Manager.Releases.Initialize (Context, Store'Unchecked_Access);

   if not Ada.Directories.Exists (Predicted) then
      Ada.Directories.Create_Directory (Predicted);
      Created_Predicted := True;
      declare
         File : Ada.Text_IO.File_Type;
      begin
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Predicted & "/keep");
         Ada.Text_IO.Put (File, "unrelated contents");
         Ada.Text_IO.Close (File);
      end;
   end if;
   Quality_Manager.Reproducibility.Remove_Workspace (Predicted, 600, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success and then Ada.Directories.Exists (Predicted),
           "unowned predictable workspace cannot be deleted");
   Check (600, True);
   Assert (Result.Kind = Quality_Manager.Results.Success and then Checks.Release_Checks_Passed,
           "real committed candidate qualifies in independent checkouts: " & Quality_Manager.Results.Message (Result));
   Assert (Ada.Directories.Exists (Predicted), "qualification preserves predictable preexisting directory");
   if Created_Predicted then
      Assert (Quality_Manager.Release_Policy.Read_Regular_File (Predicted & "/keep") = "unrelated contents" & ASCII.LF,
              "qualification preserves unrelated contents");
   end if;
   Assert (not Ada.Directories.Exists (Path ("bin")), "local checks never build in the candidate project");
   Quality_Manager.Reproducibility.Remove_Workspace (To_String (Workspace), 903, Result);
   Assert (Result.Kind = Quality_Manager.Results.Integrity_Error and then Ada.Directories.Exists (Root),
           "workspace ownership is bound to the exact operation");
   declare
      Marker : constant String := Quality_Manager.Release_Policy.Read_Regular_File (To_String (Workspace) & "/owner");
   begin
      Write ("../owner", "incorrect marker");
      Quality_Manager.Reproducibility.Remove_Workspace (To_String (Workspace), 902, Result);
      Assert (Result.Kind /= Quality_Manager.Results.Success and then Ada.Directories.Exists (Root),
              "cleanup revalidates the persisted ownership marker immediately before deletion");
      Write ("../owner", Marker);
   end;

   Write ("src/untracked.ads", "package Untracked is end Untracked;");
   Check (601);
   Assert (Result.Kind = Quality_Manager.Results.Stale_Evidence,
           "untracked Ada source is rejected before qualification");
   Ada.Directories.Delete_File (Path ("src/untracked.ads"));
   Write ("ignored.ads", "package Ignored is end Ignored;");
   Check (602);
   Assert (Result.Kind = Quality_Manager.Results.Stale_Evidence,
           "ignored authored files cannot enter qualification");
   Ada.Directories.Delete_File (Path ("ignored.ads"));

   Write ("qm_nondeterministic_output.fixture", "fixture");
   Commit;
   Check (603);
   Assert (Result.Kind = Quality_Manager.Results.Negative_Result and then not Checks.Reproducible_Build,
           "declared distributable in nonstandard output directory participates in reproducibility");
   Ada.Directories.Delete_File (Path ("qm_nondeterministic_output.fixture"));
   Commit;

   Write ("qm_add_source.fixture", "fixture");
   Commit;
   Check (605);
   Assert (Result.Kind = Quality_Manager.Results.Negative_Result and then not Checks.Source_Unchanged,
           "a successful build adding an undeclared Ada unit fails source-integrity checks");
   declare
      Original : constant String := Quality_Manager.Release_Policy.Read_Regular_File
        (Fixture_Root & "/quality-manager-release.json");
   begin
      Write (Quality_Manager.Release_Policy.File_Name,
        Replaced (Original, """artifacts"": [", """artifacts"": ["
          & "{""kind"":""generated_source"",""path"":""src/added.adb""},"));
      Commit;
      Check (606);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Checks.Source_Unchanged,
              "explicit generated-source policy permits the addition and compares it as a required artifact");
      Write (Quality_Manager.Release_Policy.File_Name, Original);
      Ada.Directories.Delete_File (Path ("qm_add_source.fixture"));
      Commit;
   end;
   Check_Lease (False);
   Check_Lease (True);

   declare
      Copy, Before, After : Unbounded_String;
      procedure Add (Name : String) is
         File : Ada.Text_IO.File_Type;
      begin
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, To_String (Copy) & "/tree/obj/" & Name);
         Ada.Text_IO.Put (File, "added input");
         Ada.Text_IO.Close (File);
      end Add;
      procedure Manifest is
      begin
         Quality_Manager.Reproducibility.Source_Manifest
           (Root, To_String (Copy) & "/tree", After, Result, Inventory => Inventory);
         Assert (Result.Kind = Quality_Manager.Results.Success, "complete workspace source scan succeeds");
      end Manifest;
   begin
      Quality_Manager.Release_Policy.Load (Root, Inventory, Result);
      Quality_Manager.Reproducibility.Source_Manifest (Root, Root, Before, Result);
      Quality_Manager.Reproducibility.Prepare_Clean_Workspace (Root, 997, Copy, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "source inventory comparison workspace prepared");
      Ada.Directories.Create_Path (To_String (Copy) & "/tree/obj");
      Add ("compiled.o");
      Manifest;
      Assert (Before = After, "known new compiler intermediates do not masquerade as authored input");
      Add ("added.adb");
      Manifest;
      Assert (Before /= After, "an Ada source addition inside obj remains part of source integrity");
      Ada.Directories.Delete_File (To_String (Copy) & "/tree/obj/added.adb");
      Add ("generated.py");
      Manifest;
      Assert (Before /= After, "unknown generated scripts are not excluded by their directory name");
      Ada.Directories.Delete_File (To_String (Copy) & "/tree/obj/generated.py");
      Ada.Directories.Delete_File (To_String (Copy) & "/tree/src/quality_manager_release_fixture.adb");
      Manifest;
      Assert (Before /= After, "independent inventories still detect deletion of original source");
      Quality_Manager.Reproducibility.Remove_Workspace (To_String (Copy), 997, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "comparison workspace cleanup verifies ownership");
   end;

   Quality_Manager.Release_Policy.Load (Root, Inventory, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "release policy inventory loads");
   Ada.Directories.Create_Path (Path ("obj/gnatprove"));
   Write ("obj/gnatprove/quality_manager_release_fixture.spark", Valid_Report);
   Assert (Quality_Manager.Release_Policy.Valid_Proof (Root, Inventory),
           "structured proof evidence establishes a nonzero discharged obligation for the expected unit");
   for Bad of Text_Array'
     (To_Unbounded_String (Replaced (Valid_Report, """proof"":[", """proof"":[],""unused"":[")),
      To_Unbounded_String (Replaced (Valid_Report, """info""", """medium""")),
      To_Unbounded_String (Replaced (Valid_Report, "PROGRESS_PROOF", "PROGRESS_FLOW")),
      To_Unbounded_String (Replaced (Valid_Report, """all""", """spec""")),
      To_Unbounded_String (Replaced (Valid_Report, """skip_proof"":[]", """skip_proof"":[1]")),
      To_Unbounded_String (Replaced (Valid_Report, "quality_manager_release_fixture.adb", "unexpected.adb")),
      To_Unbounded_String (Replaced (Valid_Report, """prover""", """unknown""")),
      To_Unbounded_String
        ("Summary of SPARK analysis" & ASCII.LF & "Analyzed 0 units" & ASCII.LF & "fixture and proved (0 checks)"))
   loop
      Write ("obj/gnatprove/quality_manager_release_fixture.spark", To_String (Bad));
      Assert (not Quality_Manager.Release_Policy.Valid_Proof (Root, Inventory),
              "zero obligations and plausible prose cannot establish proof coverage");
   end loop;
   Write ("obj/gnatprove/quality_manager_release_fixture.spark", Valid_Report);
   Inventory.Units.Append
     (Quality_Manager.Release_Policy.Proof_Unit'
        (To_Unbounded_String ("src/missing.adb"), To_Unbounded_String ("obj/gnatprove/missing.spark")));
   Assert (not Quality_Manager.Release_Policy.Valid_Proof (Root, Inventory),
           "every expected proof unit needs matching evidence");
   declare
      Deleted : constant Hostkit.FS.Delete_Tree_Outcome := Hostkit.FS.Delete_Tree_No_Follow (Path ("obj"));
      use type Hostkit.FS.Delete_Tree_Outcome;
   begin
      Assert (Deleted = Hostkit.FS.Tree_Deleted, "proof fixtures removed");
   end;
   declare
      Original : constant String := Quality_Manager.Release_Policy.Read_Regular_File
        (Fixture_Root & "/quality-manager-release.json");
   begin
      for Bad of Text_Array'
        (To_Unbounded_String (Replaced (Original, """schema_version"": 1", """schema_version"": 99")),
         To_Unbounded_String (Replaced (Original, """executable""", """unknown""")),
         To_Unbounded_String (Replaced (Original, "bin/release-fixture-artifact", "../outside")),
         To_Unbounded_String (Replaced (Original, "bin/release-fixture-artifact", "/outside")),
         To_Unbounded_String (Replaced (Original, "bin/release-fixture-artifact", "bad:path")),
         To_Unbounded_String (Replaced (Original, "quality_manager_release_fixture.gpr", "missing.gpr")),
         To_Unbounded_String (Replaced (Original, "quality_manager_release_fixture.spark", "other.spark")),
         To_Unbounded_String (Replaced (Original, """proof_units"": [", """proof_units"": ["
           & "{""source"":""src/quality_manager_release_fixture.adb"","
           & """report"":""obj/gnatprove/quality_manager_release_fixture.spark""},")))
      loop
         Write (Quality_Manager.Release_Policy.File_Name, To_String (Bad));
         Quality_Manager.Release_Policy.Load (Root, Inventory, Result);
         Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract,
                 "release inventories reject unknown contracts, unsafe paths and ambiguous proof units");
      end loop;
      Ada.Directories.Delete_File (Path (Quality_Manager.Release_Policy.File_Name));
      Quality_Manager.Release_Policy.Load (Root, Inventory, Result);
      Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract,
              "a missing release inventory cannot supply default artifact or proof coverage");
      Write (Quality_Manager.Release_Policy.File_Name, Original);
   end;

   --  Freeze the restored policy after adversarial parsing fixtures.
   Commit;
   Release_Candidate := Candidate;
   Quality_Manager.Releases.Create
     (Context, (To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000"), 7, To_Unbounded_String (Root)),
      To_String (Candidate), "source", "policy", "toolchain", "config", Release_Id, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "dry-run release candidate created");
   declare
      Quality : Quality_Manager.Integrations.Quality.Adapter;
      Decision : Quality_Manager.Releases.Qualification_Decision;
      Retry_Id, Saved_Failure : Unbounded_String;
      Number : Positive;
      Record_Item : Quality_Manager.Storage.Stored_Entity;
      Prefix : Unbounded_String;
   begin
      Quality_Manager.Integrations.Quality.Initialize (Quality, Tool, "release-quality.db", Root);
      Quality_Manager.Releases.Create
        (Context, (To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000"), 7, To_Unbounded_String (Root)),
         To_String (Candidate), "candidate-source", "policy", "toolchain", "retry-config", Retry_Id, Result);
      Quality_Manager.Releases.Qualify_With_Tools
        (Context, Quality, To_String (Retry_Id), "/no-such-release-tool", "/usr/bin/git", Decision, Result);
      Assert (Result.Kind = Quality_Manager.Results.Execution_Error, "missing build tool records a failed attempt: "
              & Result.Kind'Image & " " & Quality_Manager.Results.Message (Result));
      Prefix := To_Unbounded_String ("release-attempt:" & To_String (Retry_Id) & ":1:");
      Quality_Manager.Storage.Read (Store, To_String (Prefix) & "1:result", Record_Item, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "first qualification failure remains durable");
      Saved_Failure := Record_Item.Payload;
      Record_Item :=
        (Internal_Id => 1, Kind => Quality_Manager.Storage.Release_Record,
         Entity_Key => To_Unbounded_String ("release-evidence-chunk:" & To_String (Retry_Id) & ":1:1:1"),
         State => To_Unbounded_String ("CHUNK"), Payload => To_Unbounded_String ("partial failed output"),
         Terminal => True, Generation => 1);
      Quality_Manager.Storage.Put (Store, Record_Item, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success,
              "failure injection preserves partial evidence for attempt one");
      Quality_Manager.Releases.Qualify_With_Tools
        (Context, Quality, To_String (Retry_Id), Tool, "/usr/bin/git", Decision, Result);
      Assert (Result.Kind = Quality_Manager.Results.Execution_Error, "recovery adopts the same failed attempt");
      Quality_Manager.Releases.Begin_Qualification_Attempt
        (Context, To_String (Retry_Id), "operator:""repair""\tool:1", Number, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Number = 2,
              "explicit retry authorizes a new attempt on the unchanged candidate");
      Quality_Manager.Releases.Begin_Qualification_Attempt
        (Context, To_String (Retry_Id), "operator:""repair""\tool:1", Number, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Number = 2,
              "retry token replay adopts attempt two");
      Quality_Manager.Releases.Begin_Qualification_Attempt
        (Context, To_String (Retry_Id), "operator:duplicate-active", Number, Result);
      Assert (Result.Kind = Quality_Manager.Results.Not_Ready,
              "an active attempt must be recovered before another retry");
      Quality_Manager.Releases.Qualify_With_Tools
        (Context, Quality, To_String (Retry_Id), Tool, "/usr/bin/git", Decision, Result, Qualification_Attempt => 2);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Decision.Qualified,
              "repaired tool requalifies unchanged source under the new attempt: "
              & Quality_Manager.Results.Message (Result));
      Quality_Manager.Storage.Read (Store, To_String (Prefix) & "1:result", Record_Item, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Record_Item.Payload = Saved_Failure,
              "successful retry preserves the original failed evidence");
      Quality_Manager.Storage.Read
        (Store, "release-evidence-chunk:" & To_String (Retry_Id) & ":1:1:1", Record_Item, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success
              and then To_String (Record_Item.Payload) = "partial failed output",
              "new attempt evidence never overwrites partially persisted earlier output");
      Quality_Manager.Releases.Export_Evidence
        (Context, To_String (Retry_Id), Path ("retry-evidence.json"), Result);
      Assert (Result.Kind = Quality_Manager.Results.Success
              and then Ada.Strings.Fixed.Index (Quality_Manager.Release_Policy.Read_Regular_File
                (Path ("retry-evidence.json")), """qualification_attempt"":2") > 0,
              "export selects the successful attempt while retaining failed output history");
      Ada.Directories.Delete_File (Path ("retry-evidence.json"));
      Quality_Manager.Releases.Create
        (Context, (To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000"), 7, To_Unbounded_String (Root)),
         To_String (Candidate), "candidate-source", "policy", "toolchain", "retry-config", Retry_Id, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "candidate creation is idempotent after qualification");
      Quality_Manager.Releases.Qualify_With_Tools
        (Context, Quality, To_String (Retry_Id), Tool, "/usr/bin/git", Decision, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Decision.Qualified,
              "repeated creation cannot reset a qualified candidate or its attempt history");
      Quality_Manager.Releases.Begin_Qualification_Attempt
        (Context, To_String (Retry_Id), "operator:already-qualified", Number, Result);
      Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "successful qualification cannot be retried");
      declare
         Recovery_Store : aliased Quality_Manager.Storage.Store;
         Recovery_Context : Quality_Manager.Releases.Context;
         Original_Digest : constant Unbounded_String := Decision.Bundle_Digest;
      begin
         Quality_Manager.Storage.Close (Store, Result);
         Ada.Directories.Copy_File
           (To_String (Workspace) & "/state.db", To_String (Workspace) & "/retry-recovery.db");
         QM_Storage_Faults.Delete
           (To_String (Workspace) & "/retry-recovery.db", To_String (Prefix) & "2:result");
         Quality_Manager.Storage.Open (Store, To_String (Workspace) & "/state.db", True, Result);
         Quality_Manager.Storage.Open
           (Recovery_Store, To_String (Workspace) & "/retry-recovery.db", True, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success and then
                   Quality_Manager.Storage.Identity (Recovery_Store) = Quality_Manager.Storage.Identity (Store),
                 "physical checkpoint preserves installation identity, immutable requests and phase history");
         Quality_Manager.Releases.Initialize (Recovery_Context, Recovery_Store'Unchecked_Access);
         Quality_Manager.Releases.Qualify_With_Tools
           (Recovery_Context, Quality, To_String (Retry_Id), "/no-such-release-tool", "/usr/bin/git",
            Decision, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success and then Decision.Qualified
                 and then Decision.Bundle_Digest = Original_Digest,
                 "recovery after phase completion adopts the same attempt without another build");
         Quality_Manager.Releases.Begin_Qualification_Attempt
           (Recovery_Context, To_String (Retry_Id), "", Number, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success and then Number = 2,
                 "crash recovery never advances the qualification attempt number");
         Quality_Manager.Storage.Close (Recovery_Store, Result);
      end;
      declare
         Budget_Id : Unbounded_String;
      begin
         Quality_Manager.Releases.Create
           (Context, (To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000"), 7, To_Unbounded_String (Root)),
            To_String (Candidate), "candidate-source", "policy", "toolchain", "retry-budget", Budget_Id, Result);
         Quality_Manager.Releases.Begin_Qualification_Attempt
           (Context, To_String (Budget_Id), "operator:without-failure", Number, Result);
         Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "retry requires a prior failed attempt");
         Quality_Manager.Releases.Begin_Qualification_Attempt
           (Context, To_String (Budget_Id), [1 .. 257 => 'x'], Number, Result);
         Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "retry authorization has a bounded size");
         for Attempt in 1 .. 16 loop
            if Attempt > 1 then
               Quality_Manager.Releases.Begin_Qualification_Attempt
                 (Context, To_String (Budget_Id), "operator:budget:" & Positive'Image (Attempt), Number, Result);
               Assert (Result.Kind = Quality_Manager.Results.Success and then Number = Attempt,
                       "each explicit retry authorizes exactly one bounded attempt");
            end if;
            Quality_Manager.Releases.Qualify_With_Tools
              (Context, Quality, To_String (Budget_Id), Tool, "/no-such-git-tool", Decision, Result);
            Assert (Result.Kind = Quality_Manager.Results.Execution_Error,
                    "failed Git preflight remains a failed attempt");
         end loop;
         Quality_Manager.Releases.Begin_Qualification_Attempt
           (Context, To_String (Budget_Id), "operator:over-budget", Number, Result);
         Assert (Result.Kind = Quality_Manager.Results.Resource_Limit, "qualification retries cannot exceed sixteen");
         Quality_Manager.Releases.Qualify_With_Tools
           (Context, Quality, To_String (Budget_Id), Tool, "/usr/bin/git", Decision, Result,
            Qualification_Attempt => 17);
         Assert (Result.Kind = Quality_Manager.Results.Authorization_Required,
                 "a caller cannot bypass retry authorization using an attempt number");
      end;
   end;
   declare
      Assessment : constant Quality_Manager.Verification.Assessment_Evidence :=
        (Assessment_Id => 12, Project_Id => 7, Project_Path => To_Unbounded_String (Root),
         Source_Fingerprint => To_Unbounded_String ("source"), Policy_Fingerprint => To_Unbounded_String ("policy"),
         Toolchain_Fingerprint => To_Unbounded_String ("toolchain"), Completed => True, Complete => True,
         Indicator_Count => 33, Violations => 0, Coverage_Basis_Points => 9_500,
         Proof_Applicable => False, Proof_Passed => False);
      Local : constant Quality_Manager.Releases.Check_Results :=
        (To_Unbounded_String (To_String (Candidate)), To_Unbounded_String ("source"), To_Unbounded_String ("config"),
         True, True, True, True, True, False, True, 9_100, True);
      References : Quality_Manager.Releases.Evidence_References;
      Decision : Quality_Manager.Releases.Qualification_Decision;
   begin
      Quality_Manager.Releases.Evaluate
        (Context, To_String (Release_Id), Assessment, Local, References, Decision, Result,
         Initial_Assessment_Id => 11);
      Assert (Result.Kind = Quality_Manager.Results.Success,
              "compatible final assessment supplies release measurements");
      Quality_Manager.Releases.Export_Evidence (Context, To_String (Release_Id), Path ("evidence.json"), Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "measurement provenance bundle exports");
      declare
         Text : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Path ("evidence.json"));
      begin
         Assert (Ada.Strings.Fixed.Index (Text, """assessment_id"":12") > 0
                 and then Ada.Strings.Fixed.Index (Text, """initial_assessment_id"":11") > 0
                 and then Ada.Strings.Fixed.Index (Text, """coverage_basis_points"":9500") > 0
                 and then Ada.Strings.Fixed.Index (Text, """local_checks_coverage_basis_points"":9100") > 0,
                 "export attributes each coverage value to its originating assessment");
      end;
      Ada.Directories.Delete_File (Path ("evidence.json"));
      declare
         Changed : Quality_Manager.Verification.Assessment_Evidence := Assessment;
      begin
         Quality_Manager.Releases.Evaluate
           (Context, To_String (Release_Id), Changed, Local, References, Decision, Result,
            Initial_Assessment_Id => 12);
         Assert (Result.Kind = Quality_Manager.Results.Negative_Result,
                 "one assessment identity cannot claim two different coverage measurements");
         Changed.Coverage_Basis_Points := 8_999;
         Quality_Manager.Releases.Evaluate
           (Context, To_String (Release_Id), Changed, Local, References, Decision, Result,
            Initial_Assessment_Id => 11);
         Assert (Result.Kind = Quality_Manager.Results.Negative_Result and then not Decision.Qualified,
                 "final assessment coverage below policy cannot borrow passing initial coverage");
         Changed := Assessment;
         Changed.Proof_Applicable := True;
         Changed.Proof_Passed := True;
         Quality_Manager.Releases.Evaluate
           (Context, To_String (Release_Id), Changed, Local, References, Decision, Result,
            Initial_Assessment_Id => 11);
         Assert (Result.Kind = Quality_Manager.Results.Negative_Result,
                 "final proof applicability cannot borrow a skipped initial proof check");
         Changed := Assessment;
         Changed.Source_Fingerprint := To_Unbounded_String ("different-source");
         Quality_Manager.Releases.Evaluate
           (Context, To_String (Release_Id), Changed, Local, References, Decision, Result,
            Initial_Assessment_Id => 11);
         Assert (Result.Kind = Quality_Manager.Results.Negative_Result,
                 "measurement origins must remain bound to the exact candidate source");
      end;
   end;
   declare
      Limits : Quality_Manager.Release_Policy.Inventory_Limits;
      Digest : Unbounded_String;
   begin
      Limits.Maximum_Files := 1;
      Quality_Manager.Reproducibility.Source_Manifest (Root, Root, Digest, Result, Limits);
      Assert (Result.Kind = Quality_Manager.Results.Resource_Limit and then Length (Digest) = 0,
              "source inventory stops at its file-count budget without incomplete evidence");
      Limits := (others => <>);
      Limits.Maximum_Manifest_Bytes := 1;
      Quality_Manager.Reproducibility.Source_Manifest (Root, Root, Digest, Result, Limits);
      Assert (Result.Kind = Quality_Manager.Results.Resource_Limit and then Length (Digest) = 0,
              "source inventory stops at its manifest-size budget");
      Limits := (others => <>);
      Limits.Maximum_Depth := 1;
      Quality_Manager.Reproducibility.Source_Manifest (Root, Root, Digest, Result, Limits);
      Assert (Result.Kind = Quality_Manager.Results.Resource_Limit, "source inventory bounds traversal depth");
      Limits := (others => <>);
      Limits.Maximum_Path_Bytes := 1;
      Quality_Manager.Reproducibility.Source_Manifest (Root, Root, Digest, Result, Limits);
      Assert (Result.Kind = Quality_Manager.Results.Resource_Limit, "source inventory bounds accumulated path bytes");
      Limits := (others => <>);
      Limits.Maximum_Hash_Bytes := 1;
      Quality_Manager.Reproducibility.Source_Manifest (Root, Root, Digest, Result, Limits);
      Assert (Result.Kind = Quality_Manager.Results.Resource_Limit, "streaming hashing also has a total byte budget");
      Quality_Manager.Release_Policy.Load (Root, Inventory, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "resource tests load the declared artifact policy");
      Inventory.Limits.Maximum_Manifest_Bytes := 1;
      Quality_Manager.Reproducibility.Artifact_Manifest (Root, Inventory, Digest, Result);
      Assert (Result.Kind = Quality_Manager.Results.Resource_Limit and then Length (Digest) = 0,
              "artifact manifests enforce the same inventory budget");
      declare
         Copy : Unbounded_String;
      begin
         Quality_Manager.Reproducibility.Prepare_Clean_Workspace (Root, 995, Copy, Result, Limits => Limits);
         Assert (Result.Kind = Quality_Manager.Results.Resource_Limit, "source-copy preparation is bounded as well");
         Quality_Manager.Reproducibility.Remove_Workspace (To_String (Copy), 995, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "limited copies retain safe ownership for cleanup");
      end;
      declare
         Original : constant String := Quality_Manager.Release_Policy.Read_Regular_File
           (Fixture_Root & "/quality-manager-release.json");
      begin
         Write (Quality_Manager.Release_Policy.File_Name,
           Replaced (Original, """schema_version"": 1,", """schema_version"": 1,""limits"":{"
             & """maximum_depth"":64,""maximum_files"":2,""maximum_path_bytes"":8388608,"
             & """maximum_manifest_bytes"":16777216,""maximum_hash_bytes"":1073741824},"));
         Commit;
         Check (604);
         Assert (Result.Kind = Quality_Manager.Results.Resource_Limit and then not Checks.Release_Checks_Passed,
                 "qualification terminates on policy inventory exhaustion without reproducibility success");
         Write (Quality_Manager.Release_Policy.File_Name, Original);
         Commit;
      end;
   end;
   Quality_Manager.Storage.Close (Store, Result);
   declare
      Before : constant String :=
        Quality_Manager.Release_Policy.Read_Regular_File (To_String (Workspace) & "/state.db");
      Before_Source, After_Source : Unbounded_String;

      --  Verify the real per-workspace identities without leaking them into the AUnit transcript.
      procedure Check_Preflight (Explicit : Boolean) is
         Previous : constant Ada.Text_IO.File_Access := Ada.Text_IO.Current_Output;
         Report : Ada.Text_IO.File_Type;
         Name : constant String := To_String (Workspace) & "/preflight.txt";
      begin
         Ada.Text_IO.Create (Report, Ada.Text_IO.Out_File, Name);
         Ada.Text_IO.Set_Output (Report);
         begin
            Quality_Manager.Releases.Qualify_Configured
              (To_String (Release_Id), Path ("preflight.toml"), True, Dry_Run => Explicit);
         exception
            when others =>
               Ada.Text_IO.Set_Output (Previous.all);
               Ada.Text_IO.Close (Report);
               raise;
         end;
         Ada.Text_IO.Set_Output (Previous.all);
         Ada.Text_IO.Close (Report);
         declare
            Text : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Name);
         begin
            Assert (Ada.Strings.Fixed.Index
                      (Text, "Release preflight: " & To_String (Release_Id) & " generation 1" & ASCII.LF &
                       "Candidate: " & To_String (Release_Candidate) & ASCII.LF) = 1,
                    "preflight reports the exact stored release and candidate");
         end;
         Ada.Directories.Delete_File (Name);
      end Check_Preflight;
   begin
      Quality_Manager.Reproducibility.Source_Manifest (Root, Root, Before_Source, Result);
      Write ("preflight.toml", "[coordinator]" & ASCII.LF & "database = """ & To_String (Workspace)
        & "/state.db""" & ASCII.LF & "[quality]" & ASCII.LF & "database = ""missing-quality.db"""
        & ASCII.LF & "[integrations]" & ASCII.LF & "ada_quality = ""/no-such-quality-tool"""
        & ASCII.LF & "[autonomy]" & ASCII.LF & "dry_run = true" & ASCII.LF);
      Check_Preflight (False);
      Write ("preflight.toml", Replaced
        (Quality_Manager.Release_Policy.Read_Regular_File (Path ("preflight.toml")),
         "dry_run = true", "dry_run = false"));
      Check_Preflight (True);
      Ada.Directories.Delete_File (Path ("preflight.toml"));
      Quality_Manager.Reproducibility.Source_Manifest (Root, Root, After_Source, Result);
      Assert (Before_Source = After_Source and then not Ada.Directories.Exists (Path ("bin")),
              "release dry-run performs no project writes or build scripts");
      Assert (Before = Quality_Manager.Release_Policy.Read_Regular_File (To_String (Workspace) & "/state.db"),
              "release dry-run preserves database bytes, leases, journals and release state");
   end;
   Cleanup;
exception
   when others =>
      Cleanup;
      raise;
end Test_Release_Safety;
