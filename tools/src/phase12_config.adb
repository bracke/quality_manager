with Ada.Containers.Indefinite_Ordered_Sets;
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

package body Phase12_Config is
   package D renames Jsonlib.Documents;
   package IO renames Ada.Streams.Stream_IO;
   package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use type D.Value_Kind;
   use type Ada.Streams.Stream_Element_Offset;
   use type IO.Count;
   Qualified_Revision : constant String := "a5dc99aca46c547b037497b694d345d123ff6a92";
   Qualified_Manifest : constant String := "2272a6781c37a48c72052841d84e0446fc4cbe4692145d1391c313ae25ea361f";
   Artifact_Root : constant String :=
     "/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-b01-production-config-20261216";
   Proof_Path : constant String := "docs/phase12/production-config-proof.json";
   Audit_Path : constant String := "docs/phase12/production-config-audit.md";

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
      Require (IO.Size (File.Handle) <= 4 * 1_024 * 1_024, "B01 text exceeds its input bound");
      declare
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File.Handle)));
         Last : Ada.Streams.Stream_Element_Offset;
         Text : String (1 .. Natural (IO.Size (File.Handle)));
      begin
         IO.Read (File.Handle, Buffer, Last);
         Require (Natural (Last) = Text'Length, "incomplete B01 text input");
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
      Require (not Jsonlib.Errors.Failed (Error), "B01 evidence requires bounded strict JSON");
      Require (Doc.Kind (Doc.Root) = D.Object_Value, "B01 evidence requires an object");
   end Parse;

   function Value (Doc : D.Document; Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
   begin
      Require (Doc.Has_Member (Node, Key), "missing B01 evidence field: " & Key);
      declare
         Found : constant D.Node := Doc.Member (Node, Key);
      begin
         Require (Doc.Kind (Found) = Kind, "mistyped B01 evidence field: " & Key);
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
               "B01 evidence object is incomplete or has additional fields");
      for Index in 1 .. Doc.Length (Node) loop
         Require (Ada.Strings.Fixed.Index (Allowed, "|" & Doc.Name (Node, Index) & "|") > 0,
                  "unsupported B01 evidence field");
      end loop;
   end Keys;

   procedure Bound (Path, Expected : String) is
   begin
      Require (Expected'Length = 64 and then (for all C of Expected => C in '0' .. '9' | 'a' .. 'f'),
               "B01 evidence digest must be canonical SHA-256");
      Require (Digest (Path) = Expected, "B01 evidence bytes changed: " & Path);
   end Bound;

   procedure Check_Manifest is
      Seen : Sets.Set;
   begin
      Bound (Artifact_Root & "/MANIFEST.sha256", Qualified_Manifest);
      for Line of Model_Runner.Framework.Lines_Of (Read (Artifact_Root & "/MANIFEST.sha256")) loop
         Require (Line'Length > 66 and then Line (Line'First + 64 .. Line'First + 65) = "  ",
                  "malformed B01 immutable evidence inventory");
         declare
            Name : constant String := Line (Line'First + 66 .. Line'Last);
         begin
            Require (Name /= "." and then Name /= ".."
                     and then (for all C of Name => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.')
                     and then not Seen.Contains (Name), "unsafe or repeated B01 artifact name");
            Bound (Artifact_Root & "/" & Name, Line (Line'First .. Line'First + 63));
            Seen.Insert (Name);
         end;
      end loop;
      Require (Seen.Contains ("receipt.json") and then Seen.Contains ("production-sources.json")
               and then Seen.Contains ("qualified-source.tar.gz"), "mandatory B01 evidence is absent");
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
      Require (Sources.Length (Sources.Root) = Expected_Count, "B01 source inventory count changed");
      Visit ("src", "src");
      Require (Count = Expected_Count, "current B01 production source closure differs from qualification");
   end Check_Sources;

   type Input_Binding is record
      Path, SHA256 : Unbounded_String;
   end record;
   Qualified_Inputs : constant array (Positive range <>) of Input_Binding :=
     [
      (To_Unbounded_String ("src/quality_manager-config.adb"),
       To_Unbounded_String ("0910a97542241ccc4d8d78cfdd8136d389490ff3ad9213c6d9646cf873adfe8d")),
      (To_Unbounded_String ("src/quality_manager-config.ads"),
       To_Unbounded_String ("7d6592bc53f609e353b9472c16ddd0fddfb2f1863d880205be8253b35d06d936")),
      (To_Unbounded_String ("src/quality_manager-config-production.adb"),
       To_Unbounded_String ("24e7535a747d02b2415fcb3a2e308d7bcd432d77a04f668d7a0fd2b333566878")),
      (To_Unbounded_String ("src/quality_manager-config-production.ads"),
       To_Unbounded_String ("961a8caf99d7e12a8bb96c0edaa44e0155e5ce75203e33eb5a95999cb5b751a4")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite.adb"),
       To_Unbounded_String ("801e359e50494bc5bdad359f73ed57834dffdb6db0a99e5c7d2ccc517fcbade4")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_production_config_admission.adb"),
       To_Unbounded_String ("7938918f14ac328bb78ff01638b9481736579d7c34b976ea54a0e2132358b394")),
      (To_Unbounded_String ("tests/src/quality_manager_test_suite-test_production_config_guards.adb"),
       To_Unbounded_String ("1325476f6b4c79c9f3caf12fdebfa9252cbaeb8367ffde342ef7b97e2f8f9b04")),
      (To_Unbounded_String ("tests/fixtures/phase12-production-config.json"),
       To_Unbounded_String ("b57c64b5009bba04d1b7e1d4b4e189868596373fd4098d5edfb0449722a6a881")),
      (To_Unbounded_String ("config/production-observe.example.json"),
       To_Unbounded_String ("b57c64b5009bba04d1b7e1d4b4e189868596373fd4098d5edfb0449722a6a881")),
      (To_Unbounded_String ("docs/phase12/production-configuration.md"),
       To_Unbounded_String ("960b454d94076d9fe93e2df32e7309c7a154d8ffe06e415a1d07781d436b7396")),
      (To_Unbounded_String ("schemas/phase12-production-config-v1.schema.json"),
       To_Unbounded_String ("1fd457b602dbad472ee9b36d0db1e8d3106e6a1eda5f8b7077e7c844cd94023f")),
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
               and then Number (Doc, C, "sources") = 192 and then Flag (Doc, C, "complete")
               and then Flag (Coverage, Coverage.Root, "files_and_lines_independently_reconciled"),
               "B01 requires complete independently reconciled production coverage at least 90 percent");
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["covered", "total", "sources"]) loop
         Require (Number (Doc, C, Key) = Number (Coverage, Coverage.Root, Key), "B01 coverage substitution");
      end loop;
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["source_fingerprint", "toolchain_fingerprint"]) loop
         Require (Text (Doc, C, Key) = Text (Coverage, Coverage.Root, Key), "B01 measurement identity changed");
      end loop;
   end Check_Coverage;

   procedure Check_Safety (Doc : D.Document) is
      Safety_Receipt : D.Document;
      Safety : D.Node;
   begin
      Safety := Value (Doc, Doc.Root, "native_safety", D.Object_Value);
      Keys (Doc, Safety, "|task|native_id|generation|invocation|audit_sha256|history_manifest_sha256|", 6);
      Require (Text (Doc, Safety, "task") = "TASK-12A-16" and then Text (Doc, Safety, "native_id") = "TASK-019"
               and then Number (Doc, Safety, "generation") = 1
               and then Text (Doc, Safety, "invocation") = "INV-000022", "B01 safety prerequisite identity changed");
      Parse (Artifact_Root & "/phase12-original-a16-complete-retention-20261216.json", Safety_Receipt);
      Require (Flag (Safety_Receipt, Safety_Receipt.Root, "all_sixteen_native_audits_completed")
               and then Flag (Safety_Receipt, Safety_Receipt.Root, "all_seven_native_gates_completed")
               and then Text (Doc, Safety, "audit_sha256") = Text (Safety_Receipt, Safety_Receipt.Root, "audit_sha256")
               and then Text (Doc, Safety, "invocation") = Text (Safety_Receipt, Safety_Receipt.Root, "invocation")
               and then Text (Doc, Safety, "history_manifest_sha256")
                 = Text (Safety_Receipt, Safety_Receipt.Root, "manifest_sha256"),
               "B01 cannot substitute retained native safety completion");
      Bound ("docs/phase12/safety-audit.md", Text (Doc, Safety, "audit_sha256"));
      Bound ("/home/bent/Projekte/Ada/model_runner/artifacts/inkling2/obj/phase12-original-a16-complete-20261216/"
             & "MANIFEST.sha256", Text (Doc, Safety, "history_manifest_sha256"));
   end Check_Safety;

   procedure Check_Envelope (Doc : D.Document) is
   begin
      Keys (Doc, Doc.Root, "|schema_version|kind|task|owner|qualified_revision|artifact_root|manifest_sha256|"
            & "source_archive_sha256|production_sources_sha256|receipt_sha256|coverage_sha256|coverage|"
            & "native_safety|production_credit|", 14);
      Require (Number (Doc, Doc.Root, "schema_version") = 1
               and then Text (Doc, Doc.Root, "kind") = "phase12-production-config-qualified-owner-ref"
               and then Text (Doc, Doc.Root, "task") = "TASK-12B-01"
               and then Text (Doc, Doc.Root, "owner") = "quality_manager"
               and then Text (Doc, Doc.Root, "qualified_revision") = Qualified_Revision
               and then Text (Doc, Doc.Root, "artifact_root") = Artifact_Root
               and then Text (Doc, Doc.Root, "manifest_sha256") = Qualified_Manifest
               and then not Flag (Doc, Doc.Root, "production_credit"), "unsupported B01 owner qualification binding");
   end Check_Envelope;

   procedure Check_Artifact_Bindings (Doc : D.Document) is
   begin
      for Name of Model_Runner.Framework.Name_Lists.Vector'
        (["qualified-source.tar.gz", "production-sources.json", "receipt.json",
          "phase12-b01-coverage-reconciliation.json"])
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
               and then Number (Receipt, Receipt.Root, "fresh_atomic_test_groups_passed") = 39
               and then Number (Receipt, Receipt.Root, "normal_sdk_parents_passed") = 12
               and then Number (Receipt, Receipt.Root, "atomic_execution_checks_passed") = 13
               and then not Flag (Receipt, Receipt.Root, "production_credit")
               and then not Flag (Receipt, Receipt.Root, "native_task_completed"),
               "B01 qualification cannot imply programme completion or production credit");
   end Check_Receipt;

   function Verify (Proof : String; Expected_SHA256 : String := "") return Binding is
      Doc, Receipt, Coverage : D.Document;
      C : D.Node;
      Result : Binding;
   begin
      Require (Ada.Directories.Full_Name (Proof) = Ada.Directories.Current_Directory & "/" & Proof_Path,
               "B01 proof requires its protected programme location");
      if Expected_SHA256 /= "" then Bound (Proof, Expected_SHA256); end if;
      Parse (Proof, Doc);
      Check_Envelope (Doc);
      Check_Manifest;
      Check_Artifact_Bindings (Doc);
      C := Value (Doc, Doc.Root, "coverage", D.Object_Value);
      Keys (Doc, C, "|covered|total|sources|complete|source_fingerprint|toolchain_fingerprint|", 6);
      Parse (Artifact_Root & "/receipt.json", Receipt);
      Parse (Artifact_Root & "/phase12-b01-coverage-reconciliation.json", Coverage);
      Check_Receipt (Receipt);
      Check_Coverage (Doc, Coverage, C);
      Check_Safety (Doc);
      Check_Sources (192);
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
          "TASK-12B-01", "TASK-12A-16", "INV-000022", "14828/16287", "Disabled", "Observe", "Supervised",
          "Autonomous", "production_credit=false", "activation_authorized=false"])
      loop
         Require (Ada.Strings.Fixed.Index (Document, Required) > 0, "B01 audit omitted required binding: " & Required);
      end loop;
   end Verify_Audit;
end Phase12_Config;
