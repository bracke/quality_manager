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

package body Phase12_Deployment is
   package D renames Jsonlib.Documents;
   package IO renames Ada.Streams.Stream_IO;
   package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use type D.Value_Kind;
   use type Ada.Streams.Stream_Element_Offset;
   use type IO.Count;
   Qualified_Revision : constant String := "d04a5e5e26cfc4fdac667a7734e513fe84d1192d";
   Qualified_Manifest : constant String := "4733ee08e01406b7836bd6951dc90a75d8897f4ed5c8f436b0ba16afdf4a46b4";
   Artifact_Root : constant String :=
     "/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-b02-deployment-inspection-20261216";
   Proof_Path : constant String := "docs/phase12/deployment-inspection-proof.json";
   Audit_Path : constant String := "docs/phase12/deployment-inspection-audit.md";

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
      Require (IO.Size (File.Handle) <= 4 * 1_024 * 1_024, "B02 text exceeds its input bound");
      declare
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File.Handle)));
         Last : Ada.Streams.Stream_Element_Offset;
         Text : String (1 .. Natural (IO.Size (File.Handle)));
      begin
         IO.Read (File.Handle, Buffer, Last);
         Require (Natural (Last) = Text'Length, "incomplete B02 text input");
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
      Require (not Jsonlib.Errors.Failed (Error), "B02 evidence requires bounded strict JSON");
      Require (Doc.Kind (Doc.Root) = D.Object_Value, "B02 evidence requires an object");
   end Parse;

   function Value (Doc : D.Document; Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
   begin
      Require (Doc.Has_Member (Node, Key), "missing B02 evidence field: " & Key);
      declare
         Found : constant D.Node := Doc.Member (Node, Key);
      begin
         Require (Doc.Kind (Found) = Kind, "mistyped B02 evidence field: " & Key);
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
               "B02 evidence object is incomplete or has additional fields");
      for Index in 1 .. Doc.Length (Node) loop
         Require (Ada.Strings.Fixed.Index (Allowed, "|" & Doc.Name (Node, Index) & "|") > 0,
                  "unsupported B02 evidence field");
      end loop;
   end Keys;

   procedure Bound (Path, Expected : String) is
   begin
      Require (Expected'Length = 64 and then (for all C of Expected => C in '0' .. '9' | 'a' .. 'f'),
               "B02 evidence digest must be canonical SHA-256");
      Require (Digest (Path) = Expected, "B02 evidence bytes changed: " & Path);
   end Bound;

   procedure Check_Manifest is
      Seen : Sets.Set;
   begin
      Bound (Artifact_Root & "/MANIFEST.sha256", Qualified_Manifest);
      for Line of Model_Runner.Framework.Lines_Of (Read (Artifact_Root & "/MANIFEST.sha256")) loop
         Require (Line'Length > 66 and then Line (Line'First + 64 .. Line'First + 65) = "  ",
                  "malformed B02 immutable evidence inventory");
         declare
            Name : constant String := Line (Line'First + 66 .. Line'Last);
         begin
            Require (Name /= "." and then Name /= ".."
                     and then (for all C of Name => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.')
                     and then not Seen.Contains (Name), "unsafe or repeated B02 artifact name");
            Bound (Artifact_Root & "/" & Name, Line (Line'First .. Line'First + 63));
            Seen.Insert (Name);
         end;
      end loop;
      Require (Seen.Contains ("receipt.json") and then Seen.Contains ("production-sources.json")
               and then Seen.Contains ("qualified-source.tar.gz"), "mandatory B02 evidence is absent");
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
      Require (Sources.Length (Sources.Root) = Expected_Count, "B02 source inventory count changed");
      Visit ("src", "src");
      Bound ("tools/src/qm_improve_state_identity.adb",
             Text (Sources, Sources.Root, "tools/src/qm_improve_state_identity.adb"));
      Count := Count + 1;
      Require (Count = Expected_Count, "current B02 production source closure differs from qualification");
   end Check_Sources;

   type Input_Binding is record
      Path, SHA256 : Unbounded_String;
   end record;
   Qualified_Inputs : constant array (Positive range <>) of Input_Binding :=
     [
      (To_Unbounded_String ("src/main.adb"),
       To_Unbounded_String ("d1dc0148393b8f85db76742d1f854c872c153f9e5c07347796d839a346a68e17")),
      (To_Unbounded_String ("src/quality_manager-cli.adb"),
       To_Unbounded_String ("0487b6c7cdd12f4eb04f03d88cd52667698a4cfb1ff2db0a208852d39ed76cbd")),
      (To_Unbounded_String ("src/quality_manager-cli.ads"),
       To_Unbounded_String ("d3fb03614a43319d6002b921915d2abbd522d94d70cff14cfcd8b70fbb5abf26")),
      (To_Unbounded_String ("src/quality_manager-reporting.adb"),
       To_Unbounded_String ("28defdb349c386eb271661a33f34a70371f4525ab386fa63858beaaa263d188c")),
      (To_Unbounded_String ("src/quality_manager-reporting.ads"),
       To_Unbounded_String ("0ff9b40414cef9ae1dedf41bd35d8e43f15bf581a7dbc90076050e3c3dd31a68")),
      (To_Unbounded_String ("tests/src/qm_adapter_fixture.adb"),
       To_Unbounded_String ("1735066b1169db962f3f88c0d1e0a05feadea173237d0c824042bd1368b34d78")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_cli.adb"),
       To_Unbounded_String ("a019a9e3b9cf0f4c6eca3ff3ac9ec892f5a2c14e30f3a74a7a784dca7b3ea096")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite.adb"),
       To_Unbounded_String ("4fbca3182ec6eb7f4316128cfda478276d33569daf934ecf2bfc5f2a32cbb2ea")),
      (To_Unbounded_String ("docs/phase12/deployment-inspection.md"),
       To_Unbounded_String ("15accdb272534f4480f7ffef4e0b8f38e3427690bdaa7859feba4171a5c93305")),
      (To_Unbounded_String ("schemas/phase12-deployment-evidence.schema.json"),
       To_Unbounded_String ("4e4e43550f1e8644e9888011f06b46dd83bb90370048dbfdae5553e01b7b0b5f")),
      (To_Unbounded_String ("src/quality_manager-deployment-evidence.adb"),
       To_Unbounded_String ("c790a5ab356b2926489b47698ad3671d7bf4ae0e73595271a05a31580473770e")),
      (To_Unbounded_String ("src/quality_manager-deployment-evidence.ads"),
       To_Unbounded_String ("683c6a30802bd381f0f1993aa7db36008eee63415875f19f3fa09f6262b52d07")),
      (To_Unbounded_String ("src/quality_manager-deployment.adb"),
       To_Unbounded_String ("8cefa0ba59807ac129b107972459345f711315405112c8ba716b650c70d57334")),
      (To_Unbounded_String ("src/quality_manager-deployment.ads"),
       To_Unbounded_String ("438589f5b857bdc792a54d5e81cb145aa4da0f0469538ff26446881d37b2848d")),
      (To_Unbounded_String ("tests/deployment_owner.gpr"),
       To_Unbounded_String ("3613ac2dca73998bf0c16a257189ea9f9fe79b4b23aa0befab6a66d0b95f685b")),
      (To_Unbounded_String ("tests/src/deployment_owner_tests.adb"),
       To_Unbounded_String ("2b0e52dceb75b0552c6eb8bfe3631682c0aafbdb362d72512baa860e3bfe0078")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_deployment_inspection.adb"),
       To_Unbounded_String ("5f76df1d02acb4fd554d2866c9eb9f0bce9d5527bcd0497b119c3f11168c7ba3")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_production_doctor_refusal.adb"),
       To_Unbounded_String ("9a7e8547c3671873cf2fb9f671ef94740b0e0b6fb210cd45c9f27cecbb5641ec")),
      (To_Unbounded_String ("tools/improve_state_identity.gpr"),
       To_Unbounded_String ("f09733f00e368fc8db06126ec2d9043724968817d176ce9540c41e619dfee9da")),
      (To_Unbounded_String ("tools/src/qm_improve_state_identity.adb"),
       To_Unbounded_String ("6267889fa9809336b4fe7756f4b03ff99f0a18924e35f4bc09ee92feb0ced18a")),
      (To_Unbounded_String ("quality_manager.gpr"),
       To_Unbounded_String ("26669995f7526ca547245bc9f47497a436a07350328fb17398e4c2be813dfd42")),
      (To_Unbounded_String ("tests/quality_manager_tests.gpr"),
       To_Unbounded_String ("2bc26f56910291de5d4441400a5d9b792cf0e50da0382e500ee853752b6cc510")),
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
               and then Number (Doc, C, "sources") = 197 and then Flag (Doc, C, "complete")
               and then Flag (Coverage, Coverage.Root, "files_and_lines_independently_reconciled"),
               "B02 requires complete independently reconciled production coverage at least 90 percent");
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["covered", "total", "sources"]) loop
         Require (Number (Doc, C, Key) = Number (Coverage, Coverage.Root, Key), "B02 coverage substitution");
      end loop;
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["source_fingerprint", "toolchain_fingerprint"]) loop
         Require (Text (Doc, C, Key) = Text (Coverage, Coverage.Root, Key), "B02 measurement identity changed");
      end loop;
   end Check_Coverage;

   procedure Check_Config (Doc : D.Document) is
      Config_Receipt : D.Document;
      Config : D.Node;
   begin
      Config := Value (Doc, Doc.Root, "native_config", D.Object_Value);
      Keys (Doc, Config, "|task|native_id|generation|invocation|audit_sha256|history_manifest_sha256|", 6);
      Require (Text (Doc, Config, "task") = "TASK-12B-01" and then Text (Doc, Config, "native_id") = "TASK-020"
               and then Number (Doc, Config, "generation") = 1
               and then Text (Doc, Config, "invocation") = "INV-000023", "B02 B01 prerequisite identity changed");
      Parse (Artifact_Root & "/phase12-original-b01-complete-retention-20261216.json", Config_Receipt);
      Require (Flag (Config_Receipt, Config_Receipt.Root, "all_seventeen_native_audits_completed")
               and then Flag (Config_Receipt, Config_Receipt.Root, "all_seven_native_gates_completed")
               and then Text (Doc, Config, "audit_sha256") = Text (Config_Receipt, Config_Receipt.Root, "audit_sha256")
               and then Text (Doc, Config, "invocation") = Text (Config_Receipt, Config_Receipt.Root, "invocation")
               and then Text (Doc, Config, "history_manifest_sha256")
                 = Text (Config_Receipt, Config_Receipt.Root, "manifest_sha256"),
               "B02 cannot substitute retained native B01 completion");
      Bound ("docs/phase12/production-config-audit.md", Text (Doc, Config, "audit_sha256"));
      Bound ("/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-original-b01-complete-20261216/"
             & "MANIFEST.sha256", Text (Doc, Config, "history_manifest_sha256"));
   end Check_Config;

   procedure Check_Envelope (Doc : D.Document) is
   begin
      Keys (Doc, Doc.Root, "|schema_version|kind|task|owner|qualified_revision|artifact_root|manifest_sha256|"
            & "source_archive_sha256|production_sources_sha256|receipt_sha256|coverage_sha256|coverage|"
            & "native_config|production_credit|", 14);
      Require (Number (Doc, Doc.Root, "schema_version") = 1
               and then Text (Doc, Doc.Root, "kind") = "phase12-deployment-inspection-qualified-owner-ref"
               and then Text (Doc, Doc.Root, "task") = "TASK-12B-02"
               and then Text (Doc, Doc.Root, "owner") = "quality_manager"
               and then Text (Doc, Doc.Root, "qualified_revision") = Qualified_Revision
               and then Text (Doc, Doc.Root, "artifact_root") = Artifact_Root
               and then Text (Doc, Doc.Root, "manifest_sha256") = Qualified_Manifest
               and then not Flag (Doc, Doc.Root, "production_credit"), "unsupported B02 owner qualification binding");
   end Check_Envelope;

   procedure Check_Artifact_Bindings (Doc : D.Document) is
   begin
      for Name of Model_Runner.Framework.Name_Lists.Vector'
        (["qualified-source.tar.gz", "production-sources.json", "receipt.json",
          "phase12-b02-coverage-reconciliation.json"])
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
               and then Number (Receipt, Receipt.Root, "fresh_atomic_test_groups_passed") = 41
               and then Number (Receipt, Receipt.Root, "normal_sdk_parents_passed") = 12
               and then Number (Receipt, Receipt.Root, "atomic_execution_checks_passed") = 14
               and then Flag (Receipt, Receipt.Root, "real_owner_helper_accepted")
               and then Flag (Receipt, Receipt.Root, "real_owner_production_doctor_accepted")
               and then not Flag (Receipt, Receipt.Root, "production_credit")
               and then not Flag (Receipt, Receipt.Root, "native_task_completed"),
               "B02 qualification cannot imply programme completion or production credit");
   end Check_Receipt;

   function Verify (Proof : String; Expected_SHA256 : String := "") return Binding is
      Doc, Receipt, Coverage : D.Document;
      C : D.Node;
      Result : Binding;
   begin
      Require (Ada.Directories.Full_Name (Proof) = Ada.Directories.Current_Directory & "/" & Proof_Path,
               "B02 proof requires its protected programme location");
      if Expected_SHA256 /= "" then Bound (Proof, Expected_SHA256); end if;
      Parse (Proof, Doc);
      Check_Envelope (Doc);
      Check_Manifest;
      Check_Artifact_Bindings (Doc);
      C := Value (Doc, Doc.Root, "coverage", D.Object_Value);
      Keys (Doc, C, "|covered|total|sources|complete|source_fingerprint|toolchain_fingerprint|", 6);
      Parse (Artifact_Root & "/receipt.json", Receipt);
      Parse (Artifact_Root & "/phase12-b02-coverage-reconciliation.json", Coverage);
      Check_Receipt (Receipt);
      Check_Coverage (Doc, Coverage, C);
      Check_Config (Doc);
      Check_Sources (197);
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
          "TASK-12B-02", "TASK-12B-01", "INV-000023", "15184/16671",
          "SHA-256", "UUID", "197", "production_credit=false", "activation_authorized=false"])
      loop
         Require (Ada.Strings.Fixed.Index (Document, Required) > 0, "B02 audit omitted required binding: " & Required);
      end loop;
      for Narrative of Model_Runner.Framework.Name_Lists.Vector'(["read-only", "simulated", "real"]) loop
         Require (Ada.Strings.Fixed.Index (Ada.Characters.Handling.To_Lower (Document), Narrative) > 0,
                  "B02 audit omitted required explanation: " & Narrative);
      end loop;
   end Verify_Audit;
end Phase12_Deployment;
