with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Finalization;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Model_Runner.Framework;

package body Phase12_Onboarding is
   package D renames Jsonlib.Documents;
   package IO renames Ada.Streams.Stream_IO;
   package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use type D.Value_Kind;
   use type Ada.Streams.Stream_Element_Offset;
   use type IO.Count;
   Qualified_Revision : constant String := "9462c282775e4e4ef842b031cf000d978aeed50b";
   Qualified_Manifest : constant String := "39299eae59ed1ff5776aa9ca70fa60d74f086bc422f873ed4d5daafbc5dc6a0c";
   Artifact_Root : constant String :=
     "/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-b07-project-onboarding-20261217";
   Proof_Path : constant String := "docs/phase12/native-onboarding-proof.json";
   Audit_Path : constant String := "docs/phase12/native-onboarding-audit.md";

   type Input_File is new Ada.Finalization.Limited_Controlled with record
      Handle : IO.File_Type;
   end record;
   overriding procedure Finalize (Item : in out Input_File);
   overriding procedure Finalize (Item : in out Input_File) is
   begin
      if IO.Is_Open (Item.Handle) then IO.Close (Item.Handle); end if;
   end Finalize;

   procedure Require (Condition : Boolean; Detail : String) is
   begin
      if not Condition then raise Constraint_Error with Detail; end if;
   end Require;

   function Digest (Path : String) return String is
      File : Input_File;
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. 65_536);
      Last : Ada.Streams.Stream_Element_Offset;
   begin
      IO.Open (File.Handle, IO.In_File, Path);
      while not IO.End_Of_File (File.Handle) loop
         IO.Read (File.Handle, Buffer, Last);
         GNAT.SHA256.Update (Hash, Buffer (1 .. Last));
      end loop;
      IO.Close (File.Handle);
      return GNAT.SHA256.Digest (Hash);
   end Digest;

   function Read (Path : String) return String is
      File : Input_File;
   begin
      IO.Open (File.Handle, IO.In_File, Path);
      Require (IO.Size (File.Handle) <= 4 * 1_024 * 1_024, "B07 text exceeds its input bound");
      declare
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File.Handle)));
         Last : Ada.Streams.Stream_Element_Offset;
         Text : String (1 .. Natural (IO.Size (File.Handle)));
      begin
         IO.Read (File.Handle, Buffer, Last);
         Require (Natural (Last) = Text'Length, "incomplete B07 text input");
         IO.Close (File.Handle);
         for Index in Text'Range loop
            Text (Index) := Character'Val (Buffer (Ada.Streams.Stream_Element_Offset (Index)));
         end loop;
         return Text;
      end;
   end Read;

   procedure Parse (Path : String; Doc : out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Read (Path), Doc, Error,
         (Max_Depth => 16, Max_Length => 4 * 1_024 * 1_024, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error), "B07 evidence requires bounded strict JSON");
      Require (Doc.Kind (Doc.Root) = D.Object_Value, "B07 evidence requires an object");
   end Parse;

   function Value (Doc : D.Document; Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
   begin
      Require (Doc.Has_Member (Node, Key), "missing B07 evidence field: " & Key);
      declare
         Found : constant D.Node := Doc.Member (Node, Key);
      begin
         Require (Doc.Kind (Found) = Kind, "mistyped B07 evidence field: " & Key);
         return Found;
      end;
   end Value;

   function Text (Doc : D.Document; Node : D.Node; Key : String) return String is
     (Doc.As_String (Value (Doc, Node, Key, D.String_Value)));
   function Number (Doc : D.Document; Node : D.Node; Key : String) return Long_Long_Integer is
     (Doc.As_Integer (Value (Doc, Node, Key, D.Integer_Value)));
   function Flag (Doc : D.Document; Node : D.Node; Key : String) return Boolean is
     (Doc.As_Boolean (Value (Doc, Node, Key, D.Boolean_Value)));

   procedure Keys (Doc : D.Document; Node : D.Node; Allowed : String; Count : Natural) is
   begin
      Require (Doc.Kind (Node) = D.Object_Value and then Doc.Length (Node) = Count,
               "B07 evidence object is incomplete or has additional fields");
      for Index in 1 .. Doc.Length (Node) loop
         Require (Ada.Strings.Fixed.Index (Allowed, "|" & Doc.Name (Node, Index) & "|") > 0,
                  "unsupported B07 evidence field");
      end loop;
   end Keys;

   procedure Bound (Path, Expected : String) is
   begin
      Require (Expected'Length = 64 and then (for all C of Expected => C in '0' .. '9' | 'a' .. 'f'),
               "B07 evidence digest must be canonical SHA-256");
      Require (Digest (Path) = Expected, "B07 evidence bytes changed: " & Path);
   end Bound;

   procedure Check_Manifest (Root, Manifest : String; SDK : Boolean := False) is
      Seen : Sets.Set;
   begin
      Bound (Root & "/MANIFEST.sha256", Manifest);
      for Line of Model_Runner.Framework.Lines_Of (Read (Root & "/MANIFEST.sha256")) loop
         Require (Line'Length > 66 and then Line (Line'First + 64 .. Line'First + 65) = "  ",
                  "malformed B07 immutable evidence inventory");
         declare
            Name : constant String := Line (Line'First + 66 .. Line'Last);
         begin
            Require (Name /= "." and then Name /= ".."
                     and then (for all C of Name => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.' | '/')
                     and then Name (Name'First) /= '/'
                     and then Ada.Strings.Fixed.Index ("/" & Name & "/", "/../") = 0
                     and then not Seen.Contains (Name), "unsafe or repeated B07 artifact name");
            Bound (Root & "/" & Name, Line (Line'First .. Line'First + 63));
            Seen.Insert (Name);
         end;
      end loop;
      Require (Seen.Contains ("receipt.json") and then Seen.Contains ("qualified-source.tar.gz"),
               "mandatory B07 evidence is absent");
      if SDK then
         Require (Seen.Contains ("phase12-b06-init-owner-coverage-preparation.json")
                  and then Seen.Contains ("phase12-b06-init-owner-coverage-sources.txt"),
                  "mandatory B07 SDK production closure is absent");
      else
         Require (Seen.Contains ("production-sources.json"), "mandatory B07 coordinator source closure is absent");
      end if;
   end Check_Manifest;

   procedure Check_Sources (Expected_Count : Natural) is
      Sources : D.Document;
      Count : Natural := 0;
      procedure Visit (Directory, Prefix : String) is
         Search : Ada.Directories.Search_Type;
         Found_Entry : Ada.Directories.Directory_Entry_Type;
      begin
         Ada.Directories.Start_Search (Search, Directory, "*");
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Found_Entry);
            declare
               Name : constant String := Ada.Directories.Simple_Name (Found_Entry);
               Path : constant String := Ada.Directories.Full_Name (Found_Entry);
               Relative : constant String := Prefix & "/" & Name;
               use type Ada.Directories.File_Kind;
            begin
               if Name not in "." | ".." then
                  if Ada.Directories.Kind (Found_Entry) = Ada.Directories.Directory then Visit (Path, Relative);
                  elsif Ada.Directories.Kind (Found_Entry) = Ada.Directories.Ordinary_File
                    and then Ada.Directories.Extension (Name) in "ads" | "adb"
                  then
                     Bound (Path, Text (Sources, Sources.Root, Relative));
                     Count := Count + 1;
                  end if;
               end if;
            end;
         end loop;
         Ada.Directories.End_Search (Search);
      end Visit;
   begin
      Parse (Artifact_Root & "/production-sources.json", Sources);
      Require (Sources.Length (Sources.Root) = Expected_Count, "B07 source inventory count changed");
      Visit ("src", "src");
      Bound ("tools/src/qm_improve_state_identity.adb",
             Text (Sources, Sources.Root, "tools/src/qm_improve_state_identity.adb"));
      Count := Count + 1;
      Require (Count = Expected_Count, "current B07 production source closure differs from qualification");
   end Check_Sources;

   type Input_Binding is record
      Path, SHA256 : Unbounded_String;
   end record;
   Qualified_Inputs : constant array (Positive range <>) of Input_Binding :=
     [
      (To_Unbounded_String ("src/quality_manager-storage-records.adb"),
       To_Unbounded_String ("98fea1344e86adadf29cf8939956c56cb7f7dcac89c556adf3d66f88e8b054e9")),
      (To_Unbounded_String ("src/quality_manager-storage.adb"),
       To_Unbounded_String ("dd47de1e86015e753993165073a6c97e4c524c8d0ef3a1a51ad9f6c5bc5b7e1c")),
      (To_Unbounded_String ("src/quality_manager-storage.ads"),
       To_Unbounded_String ("46f590a70153d773abb0cd11e2a5e4cd041c6580464f90153abc62e924a776b4")),
      (To_Unbounded_String ("tests/native_workflow.gpr"),
       To_Unbounded_String ("3aac6cc6b2717977149949ad46bcba62c290d714e3cdefa60d734865534eaf02")),
      (To_Unbounded_String ("tests/src/qm_native_workflow_tests.adb"),
       To_Unbounded_String ("dc8bd4b58b0b0cff19852505b315d914e048aa921b84dd613f3129daf7caa4ba")),
      (To_Unbounded_String ("docs/phase12/project-onboarding.md"),
       To_Unbounded_String ("a8dcdc7afdde845d0457ae588e821cb2a807a46533a10e61774710c8d3e642fb")),
      (To_Unbounded_String ("schemas/project-onboarding-event-v1.json"),
       To_Unbounded_String ("5406938fde3a6fdc835d85f1b85226d8adfaa1aee9faa00e0c4b5a4cffc89df9")),
      (To_Unbounded_String ("schemas/project-onboarding-v1.json"),
       To_Unbounded_String ("362f88a64247b77ffc9875b04d7437ee1f5205ff841eb64af4a1f84564cabbf9")),
      (To_Unbounded_String ("src/quality_manager-project_onboarding.adb"),
       To_Unbounded_String ("e4b018b22df7a3aea9ca6a9cadcfca7e19421529666a388278fbccb6d39848f7")),
      (To_Unbounded_String ("src/quality_manager-project_onboarding.ads"),
       To_Unbounded_String ("fa4442466397618e4211bd9d157180e02109a5f5191d2deeb2ab05e4dbd9b728")),
      (To_Unbounded_String ("src/quality_manager-storage-commit_project_onboarding.adb"),
       To_Unbounded_String ("5ebad34c3171f3b1709ac0488fbced1942c5332c3a0c5a451723f5ac4dd77d64")),
      (To_Unbounded_String ("src/quality_manager-storage-merge_project_observation.adb"),
       To_Unbounded_String ("465b5777291d94489b4e5f145f93fc5a63bba795c3d75543c3c1eca60a7ebecf")),
      (To_Unbounded_String ("src/quality_manager-storage-put_current_record.adb"),
       To_Unbounded_String ("f863396b101c686f41be510581d05fa4b5634e7a9a34acfbb486f8f07a0b1119")),
      (To_Unbounded_String ("src/quality_manager-storage-read_onboarding_content.adb"),
       To_Unbounded_String ("e92207c39597d1e4e14537513c71a6ad79d595478a4d00d404f3b2c1c91b05b1")),
      (To_Unbounded_String ("tests/project_policy_regression.gpr"),
       To_Unbounded_String ("90c2e11031f4f6f008fdffd53a34fd0c8279da628974165894c8f3cf750ff294")),
      (To_Unbounded_String ("tests/src/qm_native_workflow_tests-check_project_onboarding.adb"),
       To_Unbounded_String ("f2a82bd4fa8cd6afce1e7e1f9537c64f54b05974f590860a95c3244c3a06d085")),
      (To_Unbounded_String ("tests/src/qm_project_policy_regression_tests.adb"),
       To_Unbounded_String ("e40442e70c2ffd7c099b01093ef8034533a5bf5aa2ed3a71901640dadf41cd30")),
      (To_Unbounded_String ("quality_manager.gpr"),
       To_Unbounded_String ("26669995f7526ca547245bc9f47497a436a07350328fb17398e4c2be813dfd42")),
      (To_Unbounded_String ("alire.toml"),
       To_Unbounded_String ("5117720875e5a3d2a5ea050c65db76459c44977dd61adb05d1e3260c4349f323")),
      (To_Unbounded_String ("tests/alire.toml"),
       To_Unbounded_String ("32272922d30f98526c526c513577d4c81bf448f5a8a97cd1bc9b08febf349c97"))];

   procedure Check_Qualified_Inputs is
   begin
      for Item of Qualified_Inputs loop Bound (To_String (Item.Path), To_String (Item.SHA256)); end loop;
   end Check_Qualified_Inputs;

   procedure Check_Coverage (Doc, Coverage : D.Document; C : D.Node) is
   begin
      Require (Number (Doc, C, "covered") > 0 and then Number (Doc, C, "total") > 0
               and then Number (Doc, C, "total") <= 1_000_000
               and then Number (Doc, C, "covered") <= Number (Doc, C, "total")
               and then Number (Doc, C, "covered") * 10 >= Number (Doc, C, "total") * 9
               and then Number (Doc, C, "sources") = 215 and then Flag (Doc, C, "complete")
               and then Flag (Coverage, Coverage.Root, "files_and_lines_independently_reconciled"),
               "B07 requires complete independently reconciled production coverage at least 90 percent");
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["covered", "total", "sources"]) loop
         Require (Number (Doc, C, Key) = Number (Coverage, Coverage.Root, Key), "B07 coverage substitution");
      end loop;
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["source_fingerprint", "toolchain_fingerprint"]) loop
         Require (Text (Doc, C, Key) = Text (Coverage, Coverage.Root, Key), "B07 measurement identity changed");
      end loop;
   end Check_Coverage;

   procedure Check_Initialization (Doc : D.Document) is
      Receipt : D.Document;
      Prior : constant D.Node := Value (Doc, Doc.Root, "native_initialization", D.Object_Value);
   begin
      Keys (Doc, Prior, "|task|native_id|generation|invocation|audit_sha256|history_manifest_sha256|", 6);
      Require (Text (Doc, Prior, "task") = "TASK-12B-06"
               and then Text (Doc, Prior, "native_id") = "TASK-025"
               and then Number (Doc, Prior, "generation") = 1
               and then Text (Doc, Prior, "invocation") = "INV-000028", "B07 prerequisite identity changed");
      Parse (Artifact_Root & "/phase12-original-b06-complete-retention-20261217.json", Receipt);
      Require (Flag (Receipt, Receipt.Root, "all_twenty_two_native_audits_completed")
               and then Flag (Receipt, Receipt.Root, "all_seven_native_gates_completed")
               and then Text (Doc, Prior, "audit_sha256") = Text (Receipt, Receipt.Root, "audit_sha256")
               and then Text (Doc, Prior, "invocation") = Text (Receipt, Receipt.Root, "invocation")
               and then Text (Doc, Prior, "history_manifest_sha256") = Text (Receipt, Receipt.Root, "manifest_sha256"),
               "B07 requires retained actual native B06 completion");
      Bound ("docs/phase12/native-initialization-audit.md", Text (Doc, Prior, "audit_sha256"));
      Bound ("/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-original-b06-complete-20261217/"
             & "MANIFEST.sha256", Text (Doc, Prior, "history_manifest_sha256"));
   end Check_Initialization;

   procedure Check_Envelope (Doc : D.Document) is
   begin
      Keys (Doc, Doc.Root, "|schema_version|kind|task|owner|qualified_revision|artifact_root|manifest_sha256|"
            & "source_archive_sha256|production_sources_sha256|receipt_sha256|coverage_sha256|coverage|"
            & "native_initialization|qualified_sdk|production_credit|", 15);
      Require (Number (Doc, Doc.Root, "schema_version") = 1
               and then Text (Doc, Doc.Root, "kind") = "phase12-project-onboarding-qualified-owner-ref"
               and then Text (Doc, Doc.Root, "task") = "TASK-12B-07"
               and then Text (Doc, Doc.Root, "owner") = "quality_manager"
               and then Text (Doc, Doc.Root, "qualified_revision") = Qualified_Revision
               and then Text (Doc, Doc.Root, "artifact_root") = Artifact_Root
               and then Text (Doc, Doc.Root, "manifest_sha256") = Qualified_Manifest
               and then not Flag (Doc, Doc.Root, "production_credit"), "unsupported B07 owner qualification binding");
   end Check_Envelope;

   procedure Check_Artifact_Bindings (Doc : D.Document) is
   begin
      for Name of Model_Runner.Framework.Name_Lists.Vector'
        (["qualified-source.tar.gz", "production-sources.json", "receipt.json",
          "evidence/phase12-b07-core-coverage-reconciliation.json"])
      loop
         declare
            Key : constant String :=
              (if Name = "qualified-source.tar.gz" then "source_archive_sha256"
               elsif Name = "production-sources.json" then "production_sources_sha256"
               elsif Name = "receipt.json" then "receipt_sha256" else "coverage_sha256");
         begin
            Bound (Artifact_Root & "/" & Name, Text (Doc, Doc.Root, Key));
         end;
      end loop;
   end Check_Artifact_Bindings;

   procedure Check_Project_Receipt (Receipt : D.Document) is
   begin
      Require (Number (Receipt, Receipt.Root, "normal_project_regression_groups_passed") = 3
               and then Number (Receipt, Receipt.Root, "fresh_project_regression_groups_passed") = 3
               and then Flag (Receipt, Receipt.Root, "all_four_project_modes_tested")
               and then Flag (Receipt, Receipt.Root, "concurrent_same_revision_writers_fenced")
               and then Flag (Receipt, Receipt.Root, "failed_history_publication_rolls_back_current_and_content")
               and then Flag (Receipt, Receipt.Root, "corrupt_history_produces_no_usable_snapshot")
               and then Flag (Receipt, Receipt.Root, "project_preferences_do_not_authorize_production"),
               "B07 project qualification lacks its concurrency, rollback or policy preservation checks");
   end Check_Project_Receipt;

   procedure Check_Receipt (Receipt : D.Document) is
   begin
      Check_Project_Receipt (Receipt);
      Require (Flag (Receipt, Receipt.Root, "qualified_owner_implementation")
               and then Text (Receipt, Receipt.Root, "qualified_owner_commit") = Qualified_Revision
               and then Number (Receipt, Receipt.Root, "normal_test_groups_passed") = 47
               and then Number (Receipt, Receipt.Root, "fresh_atomic_test_groups_passed") = 47
               and then Number (Receipt, Receipt.Root, "normal_native_workflow_groups_passed") = 3
               and then Number (Receipt, Receipt.Root, "fresh_native_workflow_groups_passed") = 3
               and then Number (Receipt, Receipt.Root, "normal_sdk_parents_passed") = 12
               and then Number (Receipt, Receipt.Root, "atomic_execution_checks_passed") = 16
               and then Flag (Receipt, Receipt.Root, "independent_signed_fixture_authority_tested")
               and then Flag (Receipt, Receipt.Root, "real_supported_sdk_and_coordinator_stores_tested")
               and then Flag (Receipt, Receipt.Root, "exact_recovery_and_existing_native_task_preservation_tested")
               and then not Flag (Receipt, Receipt.Root, "activation_authorized")
               and then not Flag (Receipt, Receipt.Root, "production_credit")
               and then not Flag (Receipt, Receipt.Root, "native_task_completed"),
               "B07 qualification cannot imply programme completion or operational authority");
   end Check_Receipt;

   procedure Check_SDK_Receipt (Receipt : D.Document; Revision : String) is
      Coverage : constant D.Node := Value (Receipt, Receipt.Root, "coverage", D.Object_Value);
   begin
      Require (Flag (Receipt, Receipt.Root, "qualified_owner_implementation")
               and then Text (Receipt, Receipt.Root, "qualified_owner_commit") = Revision
               and then Number (Receipt, Receipt.Root, "normal_tests") = 1_240
               and then Number (Receipt, Receipt.Root, "fresh_tests") = 1_240
               and then Number (Receipt, Receipt.Root, "production_sources") = 653
               and then Flag (Receipt, Receipt.Root, "actual_full_native_producer_passed")
               and then Flag (Receipt, Receipt.Root, "same_concurrency_regression_before_failed_after_passed")
               and then Number (Receipt, Coverage, "selected_sources") = 653
               and then Number (Receipt, Coverage, "covered") > 0
               and then Number (Receipt, Coverage, "total") <= 1_000_000
               and then Number (Receipt, Coverage, "covered") * 10 >= Number (Receipt, Coverage, "total") * 9
               and then Flag (Receipt, Coverage, "files_and_lines_independently_reconciled")
               and then not Flag (Receipt, Receipt.Root, "production_credit"),
               "B07 initialization SDK lacks independently complete ownership qualification");
   end Check_SDK_Receipt;

   procedure Check_Producer (Doc : D.Document) is
      Revision : constant String := "5d6137576611350327a96837c9630f16f87ffe1b";
      Manifest : constant String := "e44f9d6020f6f5dbb314f2e0204b64faec2a6fcc48f84f51a39a6b6126d4dd46";
      Root : constant String :=
        "/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-b06-init-preservation-20261216";
      Current : constant String := "/home/bent/Projekte/Ada/model_runner";
      Producer : constant D.Node := Value (Doc, Doc.Root, "qualified_sdk", D.Object_Value);
      Receipt, Inputs : D.Document;
      Sources : D.Node;
      Count : Natural := 0;
   begin
      Keys (Doc, Producer, "|owner|qualified_revision|artifact_root|manifest_sha256|executable_sha256|", 5);
      Require (Text (Doc, Producer, "owner") = "model_runner"
               and then Text (Doc, Producer, "qualified_revision") = Revision
               and then Text (Doc, Producer, "artifact_root") = Root
               and then Text (Doc, Producer, "manifest_sha256") = Manifest,
               "B07 requires its exact committed ownership-preserving SDK");
      Check_Manifest (Root, Manifest, SDK => True);
      Parse (Root & "/receipt.json", Receipt);
      Check_SDK_Receipt (Receipt, Revision);
      Require (Text (Doc, Producer, "executable_sha256") = Text (Receipt, Receipt.Root, "executable_sha256"),
               "B07 SDK executable binding changed");
      Bound (Root & "/model_runner", Text (Doc, Producer, "executable_sha256"));
      Bound (Current & "/bin/model_runner", Text (Doc, Producer, "executable_sha256"));
      Parse (Root & "/phase12-b06-init-owner-coverage-preparation.json", Inputs);
      Sources := Value (Inputs, Inputs.Root, "source_files", D.Object_Value);
      for Name of Model_Runner.Framework.Lines_Of (Read (Root & "/phase12-b06-init-owner-coverage-sources.txt")) loop
         Require (Name'Length > 4 and then Name (Name'First .. Name'First + 3) = "src/"
                  and then Ada.Strings.Fixed.Index (Name, "..") = 0, "B07 SDK source path is invalid");
         Bound (Current & "/" & Name, Text (Inputs, Sources, Name));
         Count := Count + 1;
      end loop;
      Require (Count = 653, "B07 SDK production closure changed");
   end Check_Producer;

   function Verify (Proof : String; Expected_SHA256 : String := "") return Binding is
      Doc, Receipt, Coverage : D.Document;
      C : D.Node;
      Result : Binding;
   begin
      Require (Ada.Directories.Full_Name (Proof) = Ada.Directories.Current_Directory & "/" & Proof_Path,
               "B07 proof requires its protected programme location");
      if Expected_SHA256 /= "" then Bound (Proof, Expected_SHA256); end if;
      Parse (Proof, Doc);
      Check_Envelope (Doc);
      Check_Manifest (Artifact_Root, Qualified_Manifest);
      Check_Artifact_Bindings (Doc);
      C := Value (Doc, Doc.Root, "coverage", D.Object_Value);
      Keys (Doc, C, "|covered|total|sources|complete|source_fingerprint|toolchain_fingerprint|", 6);
      Parse (Artifact_Root & "/receipt.json", Receipt);
      Parse (Artifact_Root & "/evidence/phase12-b07-core-coverage-reconciliation.json", Coverage);
      Check_Receipt (Receipt);
      Check_Producer (Doc);
      Check_Coverage (Doc, Coverage, C);
      Check_Initialization (Doc);
      Check_Sources (215);
      Check_Qualified_Inputs;
      Result.Revision := To_Unbounded_String (Qualified_Revision);
      Result.Manifest := To_Unbounded_String (Qualified_Manifest);
      Result.Source_Fingerprint := To_Unbounded_String (Text (Doc, C, "source_fingerprint"));
      return Result;
   end Verify;

   procedure Verify_Audit (Proof, Expected_SHA256 : String) is
      Checked : constant Binding := Verify (Proof, Expected_SHA256);
      Document : constant String := Read (Audit_Path);
   begin
      for Required of Model_Runner.Framework.Name_Lists.Vector'
        ([To_String (Checked.Revision), To_String (Checked.Manifest), To_String (Checked.Source_Fingerprint),
          "TASK-12B-07", "TASK-12B-06", "INV-000028", "17043/18611", "SHA-256", "UUID", "215",
          "production_credit=false", "activation_authorized=false", "configuration_only=true",
          "onboarding_default=observe", "no_source_scaffold=true", "native_identity_source=existing-owner-store",
          "policy_ceiling=global", "history=atomic-immutable", "5d6137576611350327a96837c9630f16f87ffe1b",
          "e44f9d6020f6f5dbb314f2e0204b64faec2a6fcc48f84f51a39a6b6126d4dd46"])
      loop
         Require (Ada.Strings.Fixed.Index (Document, Required) > 0, "B07 audit omitted required binding: " & Required);
      end loop;
      Require (Ada.Strings.Fixed.Index
                 (Ada.Characters.Handling.To_Lower (Document), "uuid derived from the qualified owner revision") = 0,
               "B07 UUID must be read from existing owner state, never derived from source hashes");
      for Narrative of Model_Runner.Framework.Name_Lists.Vector'(["read-only", "simulated", "real"]) loop
         Require (Ada.Strings.Fixed.Index (Ada.Characters.Handling.To_Lower (Document), Narrative) > 0,
                  "B07 audit omitted required explanation: " & Narrative);
      end loop;
   end Verify_Audit;
end Phase12_Onboarding;
