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

package body Phase12_Initialization is
   package D renames Jsonlib.Documents;
   package IO renames Ada.Streams.Stream_IO;
   package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use type D.Value_Kind;
   use type Ada.Streams.Stream_Element_Offset;
   use type IO.Count;
   Qualified_Revision : constant String := "2a1397cd79a580b766bd51b570b7acc378888922";
   Qualified_Manifest : constant String := "e8b26784331d283163b3de9d59d384481fd21c4609849d791838ea54e92ac52b";
   Artifact_Root : constant String :=
     "/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-b06-native-initialization-20261217";
   Proof_Path : constant String := "docs/phase12/native-initialization-proof.json";
   Audit_Path : constant String := "docs/phase12/native-initialization-audit.md";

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
      Require (IO.Size (File.Handle) <= 4 * 1_024 * 1_024, "B06 text exceeds its input bound");
      declare
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File.Handle)));
         Last : Ada.Streams.Stream_Element_Offset;
         Text : String (1 .. Natural (IO.Size (File.Handle)));
      begin
         IO.Read (File.Handle, Buffer, Last);
         Require (Natural (Last) = Text'Length, "incomplete B06 text input");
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
      Require (not Jsonlib.Errors.Failed (Error), "B06 evidence requires bounded strict JSON");
      Require (Doc.Kind (Doc.Root) = D.Object_Value, "B06 evidence requires an object");
   end Parse;

   function Value (Doc : D.Document; Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
   begin
      Require (Doc.Has_Member (Node, Key), "missing B06 evidence field: " & Key);
      declare
         Found : constant D.Node := Doc.Member (Node, Key);
      begin
         Require (Doc.Kind (Found) = Kind, "mistyped B06 evidence field: " & Key);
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
               "B06 evidence object is incomplete or has additional fields");
      for Index in 1 .. Doc.Length (Node) loop
         Require (Ada.Strings.Fixed.Index (Allowed, "|" & Doc.Name (Node, Index) & "|") > 0,
                  "unsupported B06 evidence field");
      end loop;
   end Keys;

   procedure Bound (Path, Expected : String) is
   begin
      Require (Expected'Length = 64 and then (for all C of Expected => C in '0' .. '9' | 'a' .. 'f'),
               "B06 evidence digest must be canonical SHA-256");
      Require (Digest (Path) = Expected, "B06 evidence bytes changed: " & Path);
   end Bound;

   procedure Check_Manifest (Root, Manifest : String; SDK : Boolean := False) is
      Seen : Sets.Set;
   begin
      Bound (Root & "/MANIFEST.sha256", Manifest);
      for Line of Model_Runner.Framework.Lines_Of (Read (Root & "/MANIFEST.sha256")) loop
         Require (Line'Length > 66 and then Line (Line'First + 64 .. Line'First + 65) = "  ",
                  "malformed B06 immutable evidence inventory");
         declare
            Name : constant String := Line (Line'First + 66 .. Line'Last);
         begin
            Require (Name /= "." and then Name /= ".."
                     and then (for all C of Name => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.' | '/')
                     and then Name (Name'First) /= '/'
                     and then Ada.Strings.Fixed.Index ("/" & Name & "/", "/../") = 0
                     and then not Seen.Contains (Name), "unsafe or repeated B06 artifact name");
            Bound (Root & "/" & Name, Line (Line'First .. Line'First + 63));
            Seen.Insert (Name);
         end;
      end loop;
      Require (Seen.Contains ("receipt.json") and then Seen.Contains ("qualified-source.tar.gz"),
               "mandatory B06 evidence is absent");
      if SDK then
         Require (Seen.Contains ("phase12-b06-init-owner-coverage-preparation.json")
                  and then Seen.Contains ("phase12-b06-init-owner-coverage-sources.txt"),
                  "mandatory B06 SDK production closure is absent");
      else
         Require (Seen.Contains ("production-sources.json"), "mandatory B06 coordinator source closure is absent");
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
      Require (Sources.Length (Sources.Root) = Expected_Count, "B06 source inventory count changed");
      Visit ("src", "src");
      Bound ("tools/src/qm_improve_state_identity.adb",
             Text (Sources, Sources.Root, "tools/src/qm_improve_state_identity.adb"));
      Count := Count + 1;
      Require (Count = Expected_Count, "current B06 production source closure differs from qualification");
   end Check_Sources;

   type Input_Binding is record
      Path, SHA256 : Unbounded_String;
   end record;
   Qualified_Inputs : constant array (Positive range <>) of Input_Binding :=
     [
      (To_Unbounded_String ("docs/phase12/native-initialization-qualification.md"),
       To_Unbounded_String ("fb511d0eca44ee646658ec0a70d1d52acad2ee9f2d39acfd538199b3c8ba23e2")),
      (To_Unbounded_String ("schemas/native-workflow-authorization-v1.json"),
       To_Unbounded_String ("d69fe40874e0beb1bc6bf9abcce20b2da2d5cade4f050f440a4a4dd03da14f65")),
      (To_Unbounded_String ("schemas/native-workflow-plan-v1.json"),
       To_Unbounded_String ("2e000828b47ad1e7cc2196c9f7ee52e5bf871e9c724258c8a03ef55f61e362bf")),
      (To_Unbounded_String ("schemas/native-workflow-policy-v1.json"),
       To_Unbounded_String ("2c53faeb6e3dacd530c776da9001abc0e7e5ea5434615e5da2527e9adb0b1a17")),
      (To_Unbounded_String ("schemas/native-workflow-project-request-v1.json"),
       To_Unbounded_String ("3b556c93b66b9978024214442f926b311c5348fa1976e7d03efb52c726b99ca6")),
      (To_Unbounded_String ("schemas/native-workflow-request-v1.json"),
       To_Unbounded_String ("5a53a386b7ad5e372a9b4e693d073b63054544d822d9e5ce9b1a3263512da97f")),
      (To_Unbounded_String ("schemas/native-workflow-response-v1.json"),
       To_Unbounded_String ("e1a337f54c7b6e671f1128ca3da6817e5ad0123df19698207cd061831a0b9603")),
      (To_Unbounded_String ("src/native/qm_native_workflow_control.adb"),
       To_Unbounded_String ("7af36cb4f49cf4774159ecde160d64be391392740361f834b78baca78a1e2a4a")),
      (To_Unbounded_String ("src/quality_manager-native_workflows-apply.adb"),
       To_Unbounded_String ("9be40465627b03dbfd363e3bfd3ffebb19cd71e3d465810a31f71b5156370467")),
      (To_Unbounded_String ("src/quality_manager-native_workflows-load.adb"),
       To_Unbounded_String ("07f75357ec33584b51c2adb67db830bb5ae889df6ceb624586190a23c3585dcc")),
      (To_Unbounded_String ("src/quality_manager-native_workflows-prepare.adb"),
       To_Unbounded_String ("b530358a03f6853dbf1b23ecedf26d975d519cd1ff266f5f26e517687b4846f2")),
      (To_Unbounded_String ("src/quality_manager-native_workflows.adb"),
       To_Unbounded_String ("4ad3626d3312de249591690b9fddf73508bcdce94164440ce6d1c8ab7261a6cc")),
      (To_Unbounded_String ("src/quality_manager-native_workflows.ads"),
       To_Unbounded_String ("23c014051bbd60213d2d5d48a2777f61c2170d5d5999b8fcaea59a4a0040eaaf")),
      (To_Unbounded_String ("tests/native_workflow.gpr"),
       To_Unbounded_String ("3e3ff73cfe127058a91e14740b45e3e14f9ae71a41b3607fde86e8662f9f773c")),
      (To_Unbounded_String ("tests/src/qm_native_workflow_incompatible_fixture.adb"),
       To_Unbounded_String ("38bcfe5652f480c54d0b74edb10c6826ec278a99bf8836f836c5c86e4bda403b")),
      (To_Unbounded_String ("tests/src/qm_native_workflow_tests.adb"),
       To_Unbounded_String ("322323fa7201b1143a4ac78c830d7878a005f11ca33516a6e40bc2909d3773d3")),
      (To_Unbounded_String ("tools/native_workflow_control.gpr"),
       To_Unbounded_String ("e0896b18fb4eee32ab36f07c3b56ffb160b20452ea9e94b3e9fe14d4b74c4b31")),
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
               and then Number (Doc, C, "sources") = 209 and then Flag (Doc, C, "complete")
               and then Flag (Coverage, Coverage.Root, "files_and_lines_independently_reconciled"),
               "B06 requires complete independently reconciled production coverage at least 90 percent");
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["covered", "total", "sources"]) loop
         Require (Number (Doc, C, Key) = Number (Coverage, Coverage.Root, Key), "B06 coverage substitution");
      end loop;
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["source_fingerprint", "toolchain_fingerprint"]) loop
         Require (Text (Doc, C, Key) = Text (Coverage, Coverage.Root, Key), "B06 measurement identity changed");
      end loop;
   end Check_Coverage;

   procedure Check_Discovery (Doc : D.Document) is
      Receipt : D.Document;
      Prior : constant D.Node := Value (Doc, Doc.Root, "native_discovery", D.Object_Value);
   begin
      Keys (Doc, Prior, "|task|native_id|generation|invocation|audit_sha256|history_manifest_sha256|", 6);
      Require (Text (Doc, Prior, "task") = "TASK-12B-05"
               and then Text (Doc, Prior, "native_id") = "TASK-024"
               and then Number (Doc, Prior, "generation") = 1
               and then Text (Doc, Prior, "invocation") = "INV-000027", "B06 prerequisite identity changed");
      Parse (Artifact_Root & "/phase12-original-b05-complete-retention-20261216.json", Receipt);
      Require (Flag (Receipt, Receipt.Root, "all_twenty_one_native_audits_completed")
               and then Flag (Receipt, Receipt.Root, "all_seven_native_gates_completed")
               and then Text (Doc, Prior, "audit_sha256") = Text (Receipt, Receipt.Root, "audit_sha256")
               and then Text (Doc, Prior, "invocation") = Text (Receipt, Receipt.Root, "invocation")
               and then Text (Doc, Prior, "history_manifest_sha256") = Text (Receipt, Receipt.Root, "manifest_sha256"),
               "B06 requires retained actual native B05 completion");
      Bound ("docs/phase12/authoritative-discovery-audit.md", Text (Doc, Prior, "audit_sha256"));
      Bound ("/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-original-b05-complete-20261216/"
             & "MANIFEST.sha256", Text (Doc, Prior, "history_manifest_sha256"));
   end Check_Discovery;

   procedure Check_Envelope (Doc : D.Document) is
   begin
      Keys (Doc, Doc.Root, "|schema_version|kind|task|owner|qualified_revision|artifact_root|manifest_sha256|"
            & "source_archive_sha256|production_sources_sha256|receipt_sha256|coverage_sha256|coverage|"
            & "native_discovery|qualified_sdk|production_credit|", 15);
      Require (Number (Doc, Doc.Root, "schema_version") = 1
               and then Text (Doc, Doc.Root, "kind") = "phase12-native-initialization-qualified-owner-ref"
               and then Text (Doc, Doc.Root, "task") = "TASK-12B-06"
               and then Text (Doc, Doc.Root, "owner") = "quality_manager"
               and then Text (Doc, Doc.Root, "qualified_revision") = Qualified_Revision
               and then Text (Doc, Doc.Root, "artifact_root") = Artifact_Root
               and then Text (Doc, Doc.Root, "manifest_sha256") = Qualified_Manifest
               and then not Flag (Doc, Doc.Root, "production_credit"), "unsupported B06 owner qualification binding");
   end Check_Envelope;

   procedure Check_Artifact_Bindings (Doc : D.Document) is
   begin
      for Name of Model_Runner.Framework.Name_Lists.Vector'
        (["qualified-source.tar.gz", "production-sources.json", "receipt.json",
          "evidence/phase12-b06-core-coverage-reconciliation.json"])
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

   procedure Check_Receipt (Receipt : D.Document) is
   begin
      Require (Flag (Receipt, Receipt.Root, "qualified_owner_implementation")
               and then Text (Receipt, Receipt.Root, "qualified_owner_commit") = Qualified_Revision
               and then Number (Receipt, Receipt.Root, "normal_test_groups_passed") = 47
               and then Number (Receipt, Receipt.Root, "fresh_atomic_test_groups_passed") = 47
               and then Number (Receipt, Receipt.Root, "normal_native_workflow_groups_passed") = 3
               and then Number (Receipt, Receipt.Root, "fresh_native_workflow_groups_passed") = 3
               and then Number (Receipt, Receipt.Root, "normal_sdk_parents_passed") = 12
               and then Number (Receipt, Receipt.Root, "atomic_execution_checks_passed") = 15
               and then Flag (Receipt, Receipt.Root, "independent_signed_fixture_authority_tested")
               and then Flag (Receipt, Receipt.Root, "real_supported_sdk_and_coordinator_stores_tested")
               and then Flag (Receipt, Receipt.Root, "exact_recovery_and_existing_native_task_preservation_tested")
               and then not Flag (Receipt, Receipt.Root, "activation_authorized")
               and then not Flag (Receipt, Receipt.Root, "production_credit")
               and then not Flag (Receipt, Receipt.Root, "native_task_completed"),
               "B06 qualification cannot imply programme completion or operational authority");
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
               "B06 initialization SDK lacks independently complete ownership qualification");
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
               "B06 requires its exact committed ownership-preserving SDK");
      Check_Manifest (Root, Manifest, SDK => True);
      Parse (Root & "/receipt.json", Receipt);
      Check_SDK_Receipt (Receipt, Revision);
      Require (Text (Doc, Producer, "executable_sha256") = Text (Receipt, Receipt.Root, "executable_sha256"),
               "B06 SDK executable binding changed");
      Bound (Root & "/model_runner", Text (Doc, Producer, "executable_sha256"));
      Bound (Current & "/bin/model_runner", Text (Doc, Producer, "executable_sha256"));
      Parse (Root & "/phase12-b06-init-owner-coverage-preparation.json", Inputs);
      Sources := Value (Inputs, Inputs.Root, "source_files", D.Object_Value);
      for Name of Model_Runner.Framework.Lines_Of (Read (Root & "/phase12-b06-init-owner-coverage-sources.txt")) loop
         Require (Name'Length > 4 and then Name (Name'First .. Name'First + 3) = "src/"
                  and then Ada.Strings.Fixed.Index (Name, "..") = 0, "B06 SDK source path is invalid");
         Bound (Current & "/" & Name, Text (Inputs, Sources, Name));
         Count := Count + 1;
      end loop;
      Require (Count = 653, "B06 SDK production closure changed");
   end Check_Producer;

   function Verify (Proof : String; Expected_SHA256 : String := "") return Binding is
      Doc, Receipt, Coverage : D.Document;
      C : D.Node;
      Result : Binding;
   begin
      Require (Ada.Directories.Full_Name (Proof) = Ada.Directories.Current_Directory & "/" & Proof_Path,
               "B06 proof requires its protected programme location");
      if Expected_SHA256 /= "" then Bound (Proof, Expected_SHA256); end if;
      Parse (Proof, Doc);
      Check_Envelope (Doc);
      Check_Manifest (Artifact_Root, Qualified_Manifest);
      Check_Artifact_Bindings (Doc);
      C := Value (Doc, Doc.Root, "coverage", D.Object_Value);
      Keys (Doc, C, "|covered|total|sources|complete|source_fingerprint|toolchain_fingerprint|", 6);
      Parse (Artifact_Root & "/receipt.json", Receipt);
      Parse (Artifact_Root & "/evidence/phase12-b06-core-coverage-reconciliation.json", Coverage);
      Check_Receipt (Receipt);
      Check_Producer (Doc);
      Check_Coverage (Doc, Coverage, C);
      Check_Discovery (Doc);
      Check_Sources (209);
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
          "TASK-12B-06", "TASK-12B-05", "INV-000027", "16541/18085", "SHA-256", "UUID", "209",
          "production_credit=false", "activation_authorized=false", "native_state_only=true",
          "created_here=owner-sdk", "no_source_scaffold=true", "native_identity_source=existing-owner-store",
          "initialization_requires=independent-signed-grant", "5d6137576611350327a96837c9630f16f87ffe1b",
          "e44f9d6020f6f5dbb314f2e0204b64faec2a6fcc48f84f51a39a6b6126d4dd46"])
      loop
         Require (Ada.Strings.Fixed.Index (Document, Required) > 0, "B06 audit omitted required binding: " & Required);
      end loop;
      Require (Ada.Strings.Fixed.Index
                 (Ada.Characters.Handling.To_Lower (Document), "uuid derived from the qualified owner revision") = 0,
               "B06 UUID must be read from existing owner state, never derived from source hashes");
      for Narrative of Model_Runner.Framework.Name_Lists.Vector'(["read-only", "simulated", "real"]) loop
         Require (Ada.Strings.Fixed.Index (Ada.Characters.Handling.To_Lower (Document), Narrative) > 0,
                  "B06 audit omitted required explanation: " & Narrative);
      end loop;
   end Verify_Audit;
end Phase12_Initialization;
