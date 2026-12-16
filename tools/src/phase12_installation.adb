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

package body Phase12_Installation is
   package D renames Jsonlib.Documents;
   package IO renames Ada.Streams.Stream_IO;
   package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use type D.Value_Kind;
   use type Ada.Streams.Stream_Element_Offset;
   use type IO.Count;
   Qualified_Revision : constant String := "8c1a291648da38b4297512033cdb6acc29b133e2";
   Qualified_Manifest : constant String := "d714901c69a3ab30dd0e803f36fcd867b7bb927b3fb43e70f640905436018a3c";
   Artifact_Root : constant String :=
     "/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-b03-deployment-application-20261216";
   Proof_Path : constant String := "docs/phase12/deployment-application-proof.json";
   Audit_Path : constant String := "docs/phase12/deployment-application-audit.md";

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
      Require (IO.Size (File.Handle) <= 4 * 1_024 * 1_024, "B03 text exceeds its input bound");
      declare
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File.Handle)));
         Last : Ada.Streams.Stream_Element_Offset;
         Text : String (1 .. Natural (IO.Size (File.Handle)));
      begin
         IO.Read (File.Handle, Buffer, Last);
         Require (Natural (Last) = Text'Length, "incomplete B03 text input");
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
      Require (not Jsonlib.Errors.Failed (Error), "B03 evidence requires bounded strict JSON");
      Require (Doc.Kind (Doc.Root) = D.Object_Value, "B03 evidence requires an object");
   end Parse;

   function Value (Doc : D.Document; Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
   begin
      Require (Doc.Has_Member (Node, Key), "missing B03 evidence field: " & Key);
      declare
         Found : constant D.Node := Doc.Member (Node, Key);
      begin
         Require (Doc.Kind (Found) = Kind, "mistyped B03 evidence field: " & Key);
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
               "B03 evidence object is incomplete or has additional fields");
      for Index in 1 .. Doc.Length (Node) loop
         Require (Ada.Strings.Fixed.Index (Allowed, "|" & Doc.Name (Node, Index) & "|") > 0,
                  "unsupported B03 evidence field");
      end loop;
   end Keys;

   procedure Bound (Path, Expected : String) is
   begin
      Require (Expected'Length = 64 and then (for all C of Expected => C in '0' .. '9' | 'a' .. 'f'),
               "B03 evidence digest must be canonical SHA-256");
      Require (Digest (Path) = Expected, "B03 evidence bytes changed: " & Path);
   end Bound;

   procedure Check_Manifest is
      Seen : Sets.Set;
   begin
      Bound (Artifact_Root & "/MANIFEST.sha256", Qualified_Manifest);
      for Line of Model_Runner.Framework.Lines_Of (Read (Artifact_Root & "/MANIFEST.sha256")) loop
         Require (Line'Length > 66 and then Line (Line'First + 64 .. Line'First + 65) = "  ",
                  "malformed B03 immutable evidence inventory");
         declare
            Name : constant String := Line (Line'First + 66 .. Line'Last);
         begin
            Require (Name /= "." and then Name /= ".."
                     and then (for all C of Name => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.')
                     and then not Seen.Contains (Name), "unsafe or repeated B03 artifact name");
            Bound (Artifact_Root & "/" & Name, Line (Line'First .. Line'First + 63));
            Seen.Insert (Name);
         end;
      end loop;
      Require (Seen.Contains ("receipt.json") and then Seen.Contains ("production-sources.json")
               and then Seen.Contains ("qualified-source.tar.gz"), "mandatory B03 evidence is absent");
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
      Require (Sources.Length (Sources.Root) = Expected_Count, "B03 source inventory count changed");
      Visit ("src", "src");
      Bound ("tools/src/qm_improve_state_identity.adb",
             Text (Sources, Sources.Root, "tools/src/qm_improve_state_identity.adb"));
      Count := Count + 1;
      Require (Count = Expected_Count, "current B03 production source closure differs from qualification");
   end Check_Sources;

   type Input_Binding is record
      Path, SHA256 : Unbounded_String;
   end record;
   Qualified_Inputs : constant array (Positive range <>) of Input_Binding :=
     [
      (To_Unbounded_String ("src/main.adb"),
       To_Unbounded_String ("42eb486bbd398fb0deba2b00a5b7abeb506d0f17f4581f47fbba54284d9253fa")),
      (To_Unbounded_String ("src/quality_manager-cli.adb"),
       To_Unbounded_String ("988fef5f7c400cc27df4582989facbd2dead32ec8836d9fe4752ae161239d4ba")),
      (To_Unbounded_String ("src/quality_manager-cli.ads"),
       To_Unbounded_String ("749c8f146d0ab18c218b2c65e989cd8e50538c084c0cb1d4e96c1757e125c013")),
      (To_Unbounded_String ("src/quality_manager-storage-open.adb"),
       To_Unbounded_String ("cfac62dad4b8f06b35977e567bb3a523560433613bdc79ed07110bf1a9c858da")),
      (To_Unbounded_String ("src/quality_manager-storage-open_store.adb"),
       To_Unbounded_String ("bff6148804d8215246196bc833184c6aa3f3311741286e16703610fe34d9f10a")),
      (To_Unbounded_String ("src/quality_manager-storage.adb"),
       To_Unbounded_String ("94641dae3fd15a287dfc822a9bd7eb0f11e37533f5c23e31aa3596bae4af3ecb")),
      (To_Unbounded_String ("src/quality_manager-storage.ads"),
       To_Unbounded_String ("2cfa42de45b9a779cb9685b2b5553cea72f7f9ff36a584fb18febc0882c8853b")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite.adb"),
       To_Unbounded_String ("2b723abdf8b2a21a14cc7c9f2747fb5b88dc73a0aa3ee8e8d69a3fb75fe87976")),
      (To_Unbounded_String ("docs/phase12/deployment-application-contract.md"),
       To_Unbounded_String ("d433f8867a03c012e81654c0dea86061ca94de8c204b5894cdf18b1a9bcdc055")),
      (To_Unbounded_String ("schemas/deployment-installation-authorization-v1.schema.json"),
       To_Unbounded_String ("50ab3a9ccdf9992522913b8e9cc9065c1126384f49df7c3de770520144d43390")),
      (To_Unbounded_String ("schemas/deployment-installation-policy-v1.schema.json"),
       To_Unbounded_String ("46302ce279b056932bd9924cc1f3371ece080b3e131620f7503eb2b46142f0b3")),
      (To_Unbounded_String ("schemas/deployment-installation-request-v1.schema.json"),
       To_Unbounded_String ("b24e24170672ae6628a547c72ad187f1c4e410ea069b91b800754caa6d269d66")),
      (To_Unbounded_String ("src/quality_manager-deployment-installation-apply.adb"),
       To_Unbounded_String ("a28eaceafe080072068bd7fabc78432eac93f33945e1229d4d78ee162b1cc4c2")),
      (To_Unbounded_String ("src/quality_manager-deployment-installation-load.adb"),
       To_Unbounded_String ("afc9b91eaaf29b0c6dccc2c02ae5fbb688539e9c6f23f3ca5e81e456e59ba2e2")),
      (To_Unbounded_String ("src/quality_manager-deployment-installation-prepare.adb"),
       To_Unbounded_String ("44e84c6ab37d5b3d0315fa2fb3a59de345c5db39e99ff767c4bf5e86ccbdc65a")),
      (To_Unbounded_String ("src/quality_manager-deployment-installation.adb"),
       To_Unbounded_String ("049f25d4b336978288133a8cba87bf643b7e4e526a77766595a5713ec6fabe00")),
      (To_Unbounded_String ("src/quality_manager-deployment-installation.ads"),
       To_Unbounded_String ("8a85c30539e431b05813dc36061f5b544f3cf0a8b7079c0c99f4d719802cc092")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_deployment_commands.adb"),
       To_Unbounded_String ("81b4f24e5b5336c19ac6c7333786bfe9fc888ad900b37acf5d229bdc1f923ebf")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_deployment_durability.adb"),
       To_Unbounded_String ("28c096b306739dca8b9ced3db656aa60b36b71818f93c8472146376bad4b0f52")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_deployment_installation.adb"),
       To_Unbounded_String ("f60a8437578e669b36988049d85ac1c1b47a1be0f12a1bbc86252d18d719e39e")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_existing_storage.adb"),
       To_Unbounded_String ("8be52c607a3e1143c1b4f61425728cec7e22250823742bc95f070d5aa58e6bf6")),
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
               and then Number (Doc, C, "sources") = 202 and then Flag (Doc, C, "complete")
               and then Flag (Coverage, Coverage.Root, "files_and_lines_independently_reconciled"),
               "B03 requires complete independently reconciled production coverage at least 90 percent");
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["covered", "total", "sources"]) loop
         Require (Number (Doc, C, Key) = Number (Coverage, Coverage.Root, Key), "B03 coverage substitution");
      end loop;
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["source_fingerprint", "toolchain_fingerprint"]) loop
         Require (Text (Doc, C, Key) = Text (Coverage, Coverage.Root, Key), "B03 measurement identity changed");
      end loop;
   end Check_Coverage;

   procedure Check_Deployment (Doc : D.Document) is
      Deployment_Receipt : D.Document;
      Deployment : D.Node;
   begin
      Deployment := Value (Doc, Doc.Root, "native_deployment", D.Object_Value);
      Keys (Doc, Deployment, "|task|native_id|generation|invocation|audit_sha256|history_manifest_sha256|", 6);
      Require (Text (Doc, Deployment, "task") = "TASK-12B-02" and then Text (Doc, Deployment, "native_id") = "TASK-021"
               and then Number (Doc, Deployment, "generation") = 1
               and then Text (Doc, Deployment, "invocation") = "INV-000024", "B03 B02 prerequisite identity changed");
      Parse (Artifact_Root & "/phase12-original-b02-complete-retention-20261216.json", Deployment_Receipt);
      Require (Flag (Deployment_Receipt, Deployment_Receipt.Root, "all_eighteen_native_audits_completed")
               and then Flag (Deployment_Receipt, Deployment_Receipt.Root, "all_seven_native_gates_completed")
               and then Text (Doc, Deployment, "audit_sha256") =
                 Text (Deployment_Receipt, Deployment_Receipt.Root, "audit_sha256")
               and then Text (Doc, Deployment, "invocation") =
                 Text (Deployment_Receipt, Deployment_Receipt.Root, "invocation")
               and then Text (Doc, Deployment, "history_manifest_sha256")
                 = Text (Deployment_Receipt, Deployment_Receipt.Root, "manifest_sha256"),
               "B03 cannot substitute retained native B02 completion");
      Bound ("docs/phase12/deployment-inspection-audit.md", Text (Doc, Deployment, "audit_sha256"));
      Bound ("/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-original-b02-complete-20261216/"
             & "MANIFEST.sha256", Text (Doc, Deployment, "history_manifest_sha256"));
   end Check_Deployment;

   procedure Check_Envelope (Doc : D.Document) is
   begin
      Keys (Doc, Doc.Root, "|schema_version|kind|task|owner|qualified_revision|artifact_root|manifest_sha256|"
            & "source_archive_sha256|production_sources_sha256|receipt_sha256|coverage_sha256|coverage|"
            & "native_deployment|production_credit|", 14);
      Require (Number (Doc, Doc.Root, "schema_version") = 1
               and then Text (Doc, Doc.Root, "kind") = "phase12-deployment-installation-qualified-owner-ref"
               and then Text (Doc, Doc.Root, "task") = "TASK-12B-03"
               and then Text (Doc, Doc.Root, "owner") = "quality_manager"
               and then Text (Doc, Doc.Root, "qualified_revision") = Qualified_Revision
               and then Text (Doc, Doc.Root, "artifact_root") = Artifact_Root
               and then Text (Doc, Doc.Root, "manifest_sha256") = Qualified_Manifest
               and then not Flag (Doc, Doc.Root, "production_credit"), "unsupported B03 owner qualification binding");
   end Check_Envelope;

   procedure Check_Artifact_Bindings (Doc : D.Document) is
   begin
      for Name of Model_Runner.Framework.Name_Lists.Vector'
        (["qualified-source.tar.gz", "production-sources.json", "receipt.json",
          "phase12-b03-coverage-reconciliation.json"])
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
               and then Number (Receipt, Receipt.Root, "fresh_atomic_test_groups_passed") = 45
               and then Number (Receipt, Receipt.Root, "normal_sdk_parents_passed") = 12
               and then Number (Receipt, Receipt.Root, "atomic_execution_checks_passed") = 14
               and then Flag (Receipt, Receipt.Root, "real_owner_helper_accepted")
               and then Flag (Receipt, Receipt.Root, "real_owner_inspection_accepted")
               and then Flag (Receipt, Receipt.Root, "real_isolated_authorized_application_accepted")
               and then Flag (Receipt, Receipt.Root, "operator_authority_explicitly_simulated")
               and then Flag (Receipt, Receipt.Root, "actual_durable_adoption_syscalls_observed")
               and then not Flag (Receipt, Receipt.Root, "activation_authorized")
               and then not Flag (Receipt, Receipt.Root, "production_credit")
               and then not Flag (Receipt, Receipt.Root, "native_task_completed"),
               "B03 qualification cannot imply programme completion or production credit");
   end Check_Receipt;

   function Verify (Proof : String; Expected_SHA256 : String := "") return Binding is
      Doc, Receipt, Coverage : D.Document;
      C : D.Node;
      Result : Binding;
   begin
      Require (Ada.Directories.Full_Name (Proof) = Ada.Directories.Current_Directory & "/" & Proof_Path,
               "B03 proof requires its protected programme location");
      if Expected_SHA256 /= "" then Bound (Proof, Expected_SHA256); end if;
      Parse (Proof, Doc);
      Check_Envelope (Doc);
      Check_Manifest;
      Check_Artifact_Bindings (Doc);
      C := Value (Doc, Doc.Root, "coverage", D.Object_Value);
      Keys (Doc, C, "|covered|total|sources|complete|source_fingerprint|toolchain_fingerprint|", 6);
      Parse (Artifact_Root & "/receipt.json", Receipt);
      Parse (Artifact_Root & "/phase12-b03-coverage-reconciliation.json", Coverage);
      Check_Receipt (Receipt);
      Check_Coverage (Doc, Coverage, C);
      Check_Deployment (Doc);
      Check_Sources (202);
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
          "TASK-12B-03", "TASK-12B-02", "INV-000024", "15733/17252",
          "SHA-256", "UUID", "202", "production_credit=false", "activation_authorized=false"])
      loop
         Require (Ada.Strings.Fixed.Index (Document, Required) > 0, "B03 audit omitted required binding: " & Required);
      end loop;
      Require (Ada.Strings.Fixed.Index
                 (Ada.Characters.Handling.To_Lower (Document),
                  "uuid derived from the qualified owner revision") = 0,
               "B03 UUID must be read from existing coordinator state, never derived from source hashes");
      Require (Ada.Strings.Fixed.Index (Document, "coordinator_identity_source=existing-store") > 0,
               "B03 audit omitted persistent coordinator identity provenance");
      for Narrative of Model_Runner.Framework.Name_Lists.Vector'(["read-only", "simulated", "real"]) loop
         Require (Ada.Strings.Fixed.Index (Ada.Characters.Handling.To_Lower (Document), Narrative) > 0,
                  "B03 audit omitted required explanation: " & Narrative);
      end loop;
   end Verify_Audit;
end Phase12_Installation;
