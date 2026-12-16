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

package body Phase12_Discovery is
   package D renames Jsonlib.Documents;
   package IO renames Ada.Streams.Stream_IO;
   package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use type D.Value_Kind;
   use type Ada.Streams.Stream_Element_Offset;
   use type IO.Count;
   Qualified_Revision : constant String := "c1a76198cb0ca2ff18c9c74ffb6f15eee5a220bb";
   Qualified_Manifest : constant String := "b6944e4caf05f06a22e358f567f78bdb6930d337adc0e474ca3247f54e861bd5";
   Artifact_Root : constant String :=
     "/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-b05-authoritative-discovery-20261216";
   Proof_Path : constant String := "docs/phase12/authoritative-discovery-proof.json";
   Audit_Path : constant String := "docs/phase12/authoritative-discovery-audit.md";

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
      Require (IO.Size (File.Handle) <= 4 * 1_024 * 1_024, "B05 text exceeds its input bound");
      declare
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File.Handle)));
         Last : Ada.Streams.Stream_Element_Offset;
         Text : String (1 .. Natural (IO.Size (File.Handle)));
      begin
         IO.Read (File.Handle, Buffer, Last);
         Require (Natural (Last) = Text'Length, "incomplete B05 text input");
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
      Require (not Jsonlib.Errors.Failed (Error), "B05 evidence requires bounded strict JSON");
      Require (Doc.Kind (Doc.Root) = D.Object_Value, "B05 evidence requires an object");
   end Parse;

   function Value (Doc : D.Document; Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
   begin
      Require (Doc.Has_Member (Node, Key), "missing B05 evidence field: " & Key);
      declare
         Found : constant D.Node := Doc.Member (Node, Key);
      begin
         Require (Doc.Kind (Found) = Kind, "mistyped B05 evidence field: " & Key);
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
               "B05 evidence object is incomplete or has additional fields");
      for Index in 1 .. Doc.Length (Node) loop
         Require (Ada.Strings.Fixed.Index (Allowed, "|" & Doc.Name (Node, Index) & "|") > 0,
                  "unsupported B05 evidence field");
      end loop;
   end Keys;

   procedure Bound (Path, Expected : String) is
   begin
      Require (Expected'Length = 64 and then (for all C of Expected => C in '0' .. '9' | 'a' .. 'f'),
               "B05 evidence digest must be canonical SHA-256");
      Require (Digest (Path) = Expected, "B05 evidence bytes changed: " & Path);
   end Bound;

   procedure Check_Manifest (Root, Manifest : String) is
      Seen : Sets.Set;
   begin
      Bound (Root & "/MANIFEST.sha256", Manifest);
      for Line of Model_Runner.Framework.Lines_Of (Read (Root & "/MANIFEST.sha256")) loop
         Require (Line'Length > 66 and then Line (Line'First + 64 .. Line'First + 65) = "  ",
                  "malformed B05 immutable evidence inventory");
         declare
            Name : constant String := Line (Line'First + 66 .. Line'Last);
         begin
            Require (Name /= "." and then Name /= ".."
                     and then (for all C of Name => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.')
                     and then not Seen.Contains (Name), "unsafe or repeated B05 artifact name");
            Bound (Root & "/" & Name, Line (Line'First .. Line'First + 63));
            Seen.Insert (Name);
         end;
      end loop;
      Require (Seen.Contains ("receipt.json") and then Seen.Contains ("production-sources.json")
               and then Seen.Contains ("qualified-source.tar.gz"), "mandatory B05 evidence is absent");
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
      Require (Sources.Length (Sources.Root) = Expected_Count, "B05 source inventory count changed");
      Visit ("src", "src");
      Bound ("tools/src/qm_improve_state_identity.adb",
             Text (Sources, Sources.Root, "tools/src/qm_improve_state_identity.adb"));
      Count := Count + 1;
      Require (Count = Expected_Count, "current B05 production source closure differs from qualification");
   end Check_Sources;

   type Input_Binding is record
      Path, SHA256 : Unbounded_String;
   end record;
   Qualified_Inputs : constant array (Positive range <>) of Input_Binding :=
     [
      (To_Unbounded_String ("src/quality_manager-integrations-quality.adb"),
       To_Unbounded_String ("9990526192babf6cf3dee617c32c97596a7bd3c4555342904c007fa23d8e0a9f")),
      (To_Unbounded_String ("src/quality_manager-integrations-quality.ads"),
       To_Unbounded_String ("046be9d23ef6bfb354ba1a1b3f997cb7e7c005315e0c6a61689097857bd00850")),
      (To_Unbounded_String ("src/quality_manager-integrations-quality-discover_eligible.adb"),
       To_Unbounded_String ("eb740b0493c7c5f5d18e13ee5b607d38faa7c91ae8e8ef58fd8301a83e514bae")),
      (To_Unbounded_String ("src/quality_manager-maintenance-run_cycle.adb"),
       To_Unbounded_String ("cdfe68087d1818f3dd061f0436e8aa48abbe5748c93c1d6659ab0f771bf1b885")),
      (To_Unbounded_String ("tests/quality_manager_tests.gpr"),
       To_Unbounded_String ("111542427610e2a5e5b35f08a60417725e6287c1d1d9820b4af62ab711b4e3f0")),
      (To_Unbounded_String ("tests/src/qm_adapter_fixture.adb"),
       To_Unbounded_String ("14f3cf64ca4b78d714fb48ef1bf23b02aed1c51587e636e93235779a53b5147d")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite.adb"),
       To_Unbounded_String ("b49162d02a9e4b612109c0f592d1e01f4d970241e7e4aa49bcd397324dd02e24")),
      (To_Unbounded_String ("tests/src/qm_discovery_fixture.adb"),
       To_Unbounded_String ("aa14889da7ca86afc9f05d0924ab231d2df9a9cbc6de175cf13b9188b6e75489")),
      (To_Unbounded_String ("tests/src/qm_discovery_owner_tests.adb"),
       To_Unbounded_String ("5c804a3c5f81b8e1d4afb4280ed8fb88cd20a573bf9b44dd883fb0ec5ac42c68")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_discovery_eligibility.adb"),
       To_Unbounded_String ("d223f906a2f2f716049239373ed0b2228c08b1fadddb96d135f6eb1fc624ecc0")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_inventory_atomicity.adb"),
       To_Unbounded_String ("140a3c954fa3fbc14bae8ef96baa976ed3975f587d2a75739b2912ffd7eb6ca3")),
      (To_Unbounded_String ("docs/phase12/authoritative-discovery.md"),
       To_Unbounded_String ("565191752b35127977141ed60ab3eef9491659d0ab6326eb5349a6fcbd634405")),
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
               and then Number (Doc, C, "sources") = 203 and then Flag (Doc, C, "complete")
               and then Flag (Coverage, Coverage.Root, "files_and_lines_independently_reconciled"),
               "B05 requires complete independently reconciled production coverage at least 90 percent");
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["covered", "total", "sources"]) loop
         Require (Number (Doc, C, Key) = Number (Coverage, Coverage.Root, Key), "B05 coverage substitution");
      end loop;
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["source_fingerprint", "toolchain_fingerprint"]) loop
         Require (Text (Doc, C, Key) = Text (Coverage, Coverage.Root, Key), "B05 measurement identity changed");
      end loop;
   end Check_Coverage;

   procedure Check_Configuration (Doc : D.Document) is
      Configuration_Receipt : D.Document;
      Configuration : D.Node;
   begin
      Configuration := Value (Doc, Doc.Root, "native_configuration", D.Object_Value);
      Keys (Doc, Configuration,
            "|task|native_id|generation|invocation|audit_sha256|history_manifest_sha256|", 6);
      Require (Text (Doc, Configuration, "task") = "TASK-12B-01"
               and then Text (Doc, Configuration, "native_id") = "TASK-020"
               and then Number (Doc, Configuration, "generation") = 1
               and then Text (Doc, Configuration, "invocation") = "INV-000023",
               "B05 B01 prerequisite identity changed");
      Parse (Artifact_Root & "/phase12-original-b01-complete-retention-20261216.json", Configuration_Receipt);
      Require (Flag (Configuration_Receipt, Configuration_Receipt.Root, "all_seventeen_native_audits_completed")
               and then Flag (Configuration_Receipt, Configuration_Receipt.Root, "all_seven_native_gates_completed")
               and then Text (Doc, Configuration, "audit_sha256") =
                 Text (Configuration_Receipt, Configuration_Receipt.Root, "audit_sha256")
               and then Text (Doc, Configuration, "invocation") =
                 Text (Configuration_Receipt, Configuration_Receipt.Root, "invocation")
               and then Text (Doc, Configuration, "history_manifest_sha256")
                 = Text (Configuration_Receipt, Configuration_Receipt.Root, "manifest_sha256"),
               "B05 cannot substitute retained native B01 completion");
      Bound ("docs/phase12/production-config-audit.md", Text (Doc, Configuration, "audit_sha256"));
      Bound ("/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-original-b01-complete-20261216/"
             & "MANIFEST.sha256", Text (Doc, Configuration, "history_manifest_sha256"));
   end Check_Configuration;

   procedure Check_Envelope (Doc : D.Document) is
   begin
      Keys (Doc, Doc.Root, "|schema_version|kind|task|owner|qualified_revision|artifact_root|manifest_sha256|"
            & "source_archive_sha256|production_sources_sha256|receipt_sha256|coverage_sha256|coverage|"
            & "native_configuration|qualified_discovery_producer|production_credit|", 15);
      Require (Number (Doc, Doc.Root, "schema_version") = 1
               and then Text (Doc, Doc.Root, "kind") = "phase12-authoritative-discovery-qualified-owner-ref"
               and then Text (Doc, Doc.Root, "task") = "TASK-12B-05"
               and then Text (Doc, Doc.Root, "owner") = "quality_manager"
               and then Text (Doc, Doc.Root, "qualified_revision") = Qualified_Revision
               and then Text (Doc, Doc.Root, "artifact_root") = Artifact_Root
               and then Text (Doc, Doc.Root, "manifest_sha256") = Qualified_Manifest
               and then not Flag (Doc, Doc.Root, "production_credit"), "unsupported B05 owner qualification binding");
   end Check_Envelope;

   procedure Check_Artifact_Bindings (Doc : D.Document) is
   begin
      for Name of Model_Runner.Framework.Name_Lists.Vector'
        (["qualified-source.tar.gz", "production-sources.json", "receipt.json",
          "phase12-b05-core-coverage-reconciliation.json"])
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
               and then Number (Receipt, Receipt.Root, "fresh_atomic_test_groups_passed") = 47
               and then Number (Receipt, Receipt.Root, "normal_sdk_parents_passed") = 12
               and then Number (Receipt, Receipt.Root, "atomic_execution_checks_passed") = 14
               and then Flag (Receipt, Receipt.Root, "real_owner_helper_accepted")
               and then Flag (Receipt, Receipt.Root, "actual_real_owner_discovery_accepted")
               and then Flag (Receipt, Receipt.Root, "owner_registry_bytes_preserved")
               and then Flag (Receipt, Receipt.Root, "missing_owner_registry_not_created")
               and then Flag (Receipt, Receipt.Root, "operator_setup_explicitly_simulated")
               and then Flag (Receipt, Receipt.Root, "complete_inventory_validated_before_coordinator_mutation")
               and then Flag (Receipt, Receipt.Root, "explicit_read_only_contract_without_fallback")
               and then not Flag (Receipt, Receipt.Root, "activation_authorized")
               and then not Flag (Receipt, Receipt.Root, "production_credit")
               and then not Flag (Receipt, Receipt.Root, "native_task_completed"),
               "B05 qualification cannot imply programme completion or operational authority");
   end Check_Receipt;

   procedure Check_Producer_Receipt (Receipt : D.Document; Revision : String) is
   begin
      Require (Flag (Receipt, Receipt.Root, "qualified_owner_implementation")
               and then Text (Receipt, Receipt.Root, "qualified_owner_commit") = Revision
               and then Text (Receipt, Receipt.Root, "scope") = "explicit read-only discovery compatibility contract"
               and then Number (Receipt, Receipt.Root, "normal_tests") = 69
               and then Number (Receipt, Receipt.Root, "fresh_atomic_tests") = 69
               and then Flag (Receipt, Receipt.Root, "canonical_cli_passed")
               and then Flag (Receipt, Receipt.Root, "explicit_add_authority_preserved")
               and then Flag (Receipt, Receipt.Root, "root_and_tests_strict_builds_passed")
               and then Flag (Receipt, Receipt.Root, "proof_applicability_unchanged")
               and then Number (Receipt, Receipt.Root, "documentation_new_warnings") = 0
               and then not Flag (Receipt, Receipt.Root, "static_new_findings")
               and then not Flag (Receipt, Receipt.Root, "production_credit"),
               "B05 discovery producer lacks independent complete qualification");
   end Check_Producer_Receipt;

   procedure Check_Producer (Doc : D.Document) is
      Revision : constant String := "378d5cddb2f54ac6447a6363e9d8e6d2520a4669";
      Manifest : constant String := "ff4ea11dcd0b54b72cbc345bc31aff596c4149b9b0319385576a2c0b80ed160e";
      Root : constant String :=
        "/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-b05-aq-discovery-contract-20261216";
      Current : constant String := Ada.Directories.Containing_Directory (Ada.Directories.Current_Directory)
        & "/ada_quality";
      Producer : constant D.Node := Value (Doc, Doc.Root, "qualified_discovery_producer", D.Object_Value);
      Receipt, Sources : D.Document;
      Coverage : D.Node;
   begin
      Keys (Doc, Producer, "|owner|qualified_revision|artifact_root|manifest_sha256|executable_sha256|", 5);
      Require (Text (Doc, Producer, "owner") = "ada_quality"
               and then Text (Doc, Producer, "qualified_revision") = Revision
               and then Text (Doc, Producer, "artifact_root") = Root
               and then Text (Doc, Producer, "manifest_sha256") = Manifest,
               "B05 requires its committed explicit read-only discovery producer");
      Check_Manifest (Root, Manifest);
      Parse (Root & "/receipt.json", Receipt);
      Check_Producer_Receipt (Receipt, Revision);
      Coverage := Value (Receipt, Receipt.Root, "coverage", D.Object_Value);
      Require (Number (Receipt, Coverage, "sources") = 204
               and then Number (Receipt, Coverage, "covered") > 0
               and then Number (Receipt, Coverage, "total") <= 1_000_000
               and then Number (Receipt, Coverage, "covered") * 10 >= Number (Receipt, Coverage, "total") * 9
               and then Flag (Receipt, Coverage, "files_and_lines_independently_reconciled"),
               "B05 discovery producer requires complete independently reconciled production coverage");
      Require (Text (Doc, Producer, "executable_sha256") = Text (Receipt, Receipt.Root, "executable_sha256"),
               "B05 discovery producer executable binding changed");
      Bound (Root & "/ada-quality", Text (Doc, Producer, "executable_sha256"));
      Bound (Current & "/bin/ada-quality", Text (Doc, Producer, "executable_sha256"));
      Parse (Root & "/production-sources.json", Sources);
      Require (Sources.Length (Sources.Root) = 204, "B05 discovery producer source closure changed");
      for Index in 1 .. Sources.Length (Sources.Root) loop
         declare
            Name : constant String := Sources.Name (Sources.Root, Index);
         begin
            Require (Name'Length > 4 and then Name (Name'First .. Name'First + 3) = "src/"
                     and then Ada.Strings.Fixed.Index (Name, "..") = 0,
                     "B05 discovery producer source path is invalid");
            Bound (Current & "/" & Name, Text (Sources, Sources.Root, Name));
         end;
      end loop;
   end Check_Producer;

   function Verify (Proof : String; Expected_SHA256 : String := "") return Binding is
      Doc, Receipt, Coverage : D.Document;
      C : D.Node;
      Result : Binding;
   begin
      Require (Ada.Directories.Full_Name (Proof) = Ada.Directories.Current_Directory & "/" & Proof_Path,
               "B05 proof requires its protected programme location");
      if Expected_SHA256 /= "" then Bound (Proof, Expected_SHA256); end if;
      Parse (Proof, Doc);
      Check_Envelope (Doc);
      Check_Manifest (Artifact_Root, Qualified_Manifest);
      Check_Artifact_Bindings (Doc);
      C := Value (Doc, Doc.Root, "coverage", D.Object_Value);
      Keys (Doc, C, "|covered|total|sources|complete|source_fingerprint|toolchain_fingerprint|", 6);
      Parse (Artifact_Root & "/receipt.json", Receipt);
      Parse (Artifact_Root & "/phase12-b05-core-coverage-reconciliation.json", Coverage);
      Check_Receipt (Receipt);
      Check_Producer (Doc);
      Check_Coverage (Doc, Coverage, C);
      Check_Configuration (Doc);
      Check_Sources (203);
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
          "TASK-12B-05", "TASK-12B-01", "INV-000023", "15903/17423",
          "SHA-256", "UUID", "203", "production_credit=false", "activation_authorized=false",
          "discovery_read_only=true", "registry_owner=ada_quality",
          "378d5cddb2f54ac6447a6363e9d8e6d2520a4669",
          "ff4ea11dcd0b54b72cbc345bc31aff596c4149b9b0319385576a2c0b80ed160e"])
      loop
         Require (Ada.Strings.Fixed.Index (Document, Required) > 0, "B05 audit omitted required binding: " & Required);
      end loop;
      Require (Ada.Strings.Fixed.Index
                 (Ada.Characters.Handling.To_Lower (Document),
                  "uuid derived from the qualified owner revision") = 0,
               "B05 UUID must be read from existing owner state, never derived from source hashes");
      Require (Ada.Strings.Fixed.Index (Document, "database_identity_source=existing-owner-store") > 0,
               "B05 audit omitted persistent owner identity provenance");
      for Narrative of Model_Runner.Framework.Name_Lists.Vector'(["read-only", "simulated", "real"]) loop
         Require (Ada.Strings.Fixed.Index (Ada.Characters.Handling.To_Lower (Document), Narrative) > 0,
                  "B05 audit omitted required explanation: " & Narrative);
      end loop;
   end Verify_Audit;
end Phase12_Discovery;
