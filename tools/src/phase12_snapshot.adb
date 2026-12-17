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

package body Phase12_Snapshot is
   package D renames Jsonlib.Documents;
   package IO renames Ada.Streams.Stream_IO;
   package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use type D.Value_Kind;
   use type Ada.Streams.Stream_Element_Offset;
   use type IO.Count;
   Projects : constant String := "/home/bent/Projekte/Ada/";
   Artifacts : constant String := Projects & "model_runner/artifacts/inkling2/obj/";
   Frozen_Proof : constant String := "a33dae372368432e9c1288d36cbacaa8450db86240d7bc11da52ba61dcc03f93";
   Proof_Path : constant String := "docs/phase12/native-snapshot-proof.json";
   Audit_Path : constant String := "docs/phase12/native-snapshot-audit.md";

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
      Require (IO.Size (File.Handle) <= 1_024 * 1_024, "B08 text exceeds its input bound");
      declare
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File.Handle)));
         Last : Ada.Streams.Stream_Element_Offset;
         Text : String (1 .. Natural (IO.Size (File.Handle)));
      begin
         IO.Read (File.Handle, Buffer, Last);
         Require (Natural (Last) = Text'Length, "incomplete B08 text input");
         IO.Close (File.Handle);
         for Index in Text'Range loop
            Text (Index) := Character'Val (Buffer (Ada.Streams.Stream_Element_Offset (Index)));
         end loop;
         return Text;
      end;
   end Read;

   procedure Parse_Text (Bytes : String; Doc : out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Bytes, Doc, Error,
         (Max_Depth => 16, Max_Length => 1_024 * 1_024, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error), "B08 evidence requires bounded strict JSON");
      Require (Doc.Kind (Doc.Root) = D.Object_Value, "B08 evidence requires an object");
   end Parse_Text;

   procedure Parse (Path : String; Doc : out D.Document) is
   begin
      Parse_Text (Read (Path), Doc);
   end Parse;

   function Value (Doc : D.Document; Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
   begin
      Require (Doc.Has_Member (Node, Key), "missing B08 evidence field: " & Key);
      declare
         Found : constant D.Node := Doc.Member (Node, Key);
      begin
         Require (Doc.Kind (Found) = Kind, "mistyped B08 evidence field: " & Key);
         return Found;
      end;
   end Value;

   function Text (Doc : D.Document; Node : D.Node; Key : String) return String is
     (Doc.As_String (Value (Doc, Node, Key, D.String_Value)));
   function Number (Doc : D.Document; Node : D.Node; Key : String) return Long_Long_Integer is
     (Doc.As_Integer (Value (Doc, Node, Key, D.Integer_Value)));
   function Flag (Doc : D.Document; Node : D.Node; Key : String) return Boolean is
     (Doc.As_Boolean (Value (Doc, Node, Key, D.Boolean_Value)));

   procedure Bound (Path, Expected : String) is
   begin
      Require (Expected'Length = 64 and then (for all C of Expected => C in '0' .. '9' | 'a' .. 'f'),
               "B08 evidence digest must be canonical SHA-256");
      Require (Digest (Path) = Expected, "B08 evidence bytes changed: " & Path);
   end Bound;

   procedure Check_Manifest (Root, Manifest : String; History : Boolean := False; Compact : Boolean := False) is
      Seen : Sets.Set;
   begin
      Bound (Root & "/MANIFEST.sha256", Manifest);
      for Line of Model_Runner.Framework.Lines_Of (Read (Root & "/MANIFEST.sha256")) loop
         Require (Line'Length > 66 and then Line (Line'First + 64 .. Line'First + 65) = "  ",
                  "malformed B08 immutable evidence inventory");
         declare
            Name : constant String := Line (Line'First + 66 .. Line'Last);
         begin
            Require (Name /= "." and then Name /= ".."
                     and then (for all C of Name => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.' | '/')
                     and then Name (Name'First) /= '/'
                     and then Ada.Strings.Fixed.Index ("/" & Name & "/", "/../") = 0
                     and then not Seen.Contains (Name), "unsafe or repeated B08 artifact name");
            if not Compact or else Name in "receipt.json" | "coverage.json" | "production-sources.json" then
               Bound (Root & "/" & Name, Line (Line'First .. Line'First + 63));
            end if;
            Seen.Insert (Name);
         end;
      end loop;
      Require (Seen.Contains ("receipt.json") and then (History or else Seen.Contains ("qualified-source.tar.gz")),
               "mandatory B08 evidence is absent");
      Require (not Compact or else Seen.Contains ("coverage.json"), "missing producer coverage");
      if not History then
         Require (Seen.Contains ("production-sources.json"), "missing B08 source closure");
      end if;
   end Check_Manifest;

   procedure Check_Sources (Owner, Root : String; Expected_Count : Natural) is
      Sources : D.Document;
      Base : constant String := (if Owner = "quality_manager" then "." else Projects & Owner);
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
               if Name not in "." | ".."
                 and then not (Owner = "model_runner" and then Prefix = "src/platform"
                               and then Name in "windows" | "macos" | "unsupported" | "non_x86")
                 and then not (Owner = "ada_quality" and then Name in
                   "ada_quality_coverage.adb" | "ada_quality_coverage-exercise_cli.adb" |
                   "ada_quality_coverage-exercise_cli-exercise_happy_assessments.adb" |
                   "ada_quality_coverage-exercise_cli-exercise_happy_reports.adb" |
                   "ada_quality_coverage-exercise_cli-exercise_happy_setup.adb")
               then
                  if Ada.Directories.Kind (Found_Entry) = Ada.Directories.Directory then Visit (Path, Relative);
                  elsif Ada.Directories.Kind (Found_Entry) = Ada.Directories.Ordinary_File
                    and then Ada.Directories.Extension (Name) in "ads" | "adb" | "c"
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
      Parse (Root & "/production-sources.json", Sources);
      Require (Sources.Length (Sources.Root) = Expected_Count, "B08 source inventory count changed");
      Visit (Base & "/src", "src");
      if Owner = "quality_manager" then
         Bound ("tools/src/qm_improve_state_identity.adb",
                Text (Sources, Sources.Root, "tools/src/qm_improve_state_identity.adb"));
         Count := Count + 1;
      end if;
      Require (Count = Expected_Count, "current B08 production source closure differs from qualification");
   end Check_Sources;

   procedure Check_Owner (Doc : D.Document; Owner : String; Entry_Node : D.Node; Coordinator : D.Document;
                          Compact : Boolean := False) is
      Root : constant String := Artifacts & Text (Doc, Entry_Node, "directory");
      Manifest : constant String := Text (Doc, Entry_Node, "manifest_sha256");
      Revision : constant String := Text (Doc, Entry_Node, "revision");
      Receipt, Coverage : D.Document;
      C : D.Node;
   begin
      Check_Manifest (Root, Manifest, Compact => Compact);
      Parse (Root & "/receipt.json", Receipt);
      Require (Text (Receipt, Receipt.Root, "task") = "TASK-12B-08"
               and then Text (Receipt, Receipt.Root, "owner") = Owner
               and then Text (Receipt, Receipt.Root, "qualified_owner_commit") = Revision
               and then Flag (Receipt, Receipt.Root, "qualified_owner_implementation")
               and then not Flag (Receipt, Receipt.Root, "production_credit"), "wrong B08 owner receipt: " & Owner);
      if Owner /= "quality_manager" then
         declare
            Producers : constant D.Node := Value (Coordinator, Coordinator.Root, "qualified_producers", D.Object_Value);
            Producer : constant D.Node := Value (Coordinator, Producers, Owner, D.Object_Value);
         begin
            Require (Text (Coordinator, Producer, "manifest_sha256") = Manifest
                     and then Text (Coordinator, Producer, "revision") = Revision
                     and then Text (Coordinator, Producer, "artifact") = Root, "unbound B08 producer: " & Owner);
         end;
      end if;
      Parse (Root & (if Owner = "quality_manager" then "/evidence/phase12-b08-core-coverage-reconciliation.json"
                     else "/coverage.json"), Coverage);
      C := Value (Receipt, Receipt.Root, "coverage", D.Object_Value);
      for Key of Model_Runner.Framework.Name_Lists.Vector'(["covered", "total", "sources"]) loop
         Require (Number (Doc, Entry_Node, Key) = Number (Coverage, Coverage.Root, Key)
                  and then Number (Doc, Entry_Node, Key) = Number (Receipt, C, Key), "B08 counts changed: " & Owner);
      end loop;
      Require (Number (Doc, Entry_Node, "covered") * 10 >= Number (Doc, Entry_Node, "total") * 9
               and then Flag (Coverage, Coverage.Root, "files_and_lines_independently_reconciled")
               and then Text (Doc, Entry_Node, "source_fingerprint") =
                 Text (Coverage, Coverage.Root, "source_fingerprint")
               and then Text (Receipt, C, "source_fingerprint") = Text (Doc, Entry_Node, "source_fingerprint"),
               "incomplete B08 coverage: " & Owner);
      Check_Sources (Owner, Root, Natural (Number (Doc, Entry_Node, "sources")));
   end Check_Owner;

   procedure Read_Proof (Proof, Expected_SHA256 : String; Doc : out D.Document) is
   begin
      Require (Ada.Directories.Full_Name (Proof) = Ada.Directories.Current_Directory & "/" & Proof_Path,
               "B08 proof requires its protected programme location");
      Require (Expected_SHA256 in "" | Frozen_Proof, "wrong frozen snapshot profile");
      --  Pin the complete reviewed document before following any artifact reference.
      declare
         Bytes : constant String := Read (Proof);
      begin
         Require (GNAT.SHA256.Digest (Bytes) = Frozen_Proof, "B08 proof substitution");
         Parse_Text (Bytes, Doc);
      end;
   end Read_Proof;

   procedure Verify_Producer (Owner, Revision, Coverage : String) is
      Doc, Coordinator : D.Document;
      Owners, QM, Node : D.Node;
   begin
      Require (Owner in "improve" | "ada_quality_summary" | "model_runner", "unsupported retained owner");
      Read_Proof (Proof_Path, "", Doc);
      Owners := Value (Doc, Doc.Root, "owners", D.Object_Value);
      QM := Value (Doc, Owners, "quality_manager", D.Object_Value);
      Node := Value (Doc, Owners, Owner, D.Object_Value);
      Parse (Artifacts & Text (Doc, QM, "directory") & "/receipt.json", Coordinator);
      Require (Revision = Text (Doc, Node, "revision") and then Coverage =
                 Ada.Strings.Fixed.Trim (Number (Doc, Node, "covered")'Image, Ada.Strings.Both)
                 & "/" & Ada.Strings.Fixed.Trim (Number (Doc, Node, "total")'Image, Ada.Strings.Both),
               "unexpected retained producer measurement");
      Check_Owner (Doc, Owner, Node, Coordinator, Compact => True);
   end Verify_Producer;

   function Verify (Proof : String; Expected_SHA256 : String := "") return Binding is
      Doc, Coordinator, History : D.Document;
      Owners, QM, Prior : D.Node;
      Safety : constant String := Artifacts & "phase12-original-a16-complete-20261216";
   begin
      Read_Proof (Proof, Expected_SHA256, Doc);
      Prior := Value (Doc, Doc.Root, "prerequisite", D.Object_Value);
      Bound ("docs/phase12/safety-audit.md", Text (Doc, Prior, "audit_sha256"));
      Check_Manifest (Safety, Text (Doc, Prior, "history_manifest_sha256"), History => True);
      Parse (Safety & "/receipt.json", History);
      Require (Flag (History, History.Root, "all_seven_native_gates_completed")
               and then Flag (History, History.Root, "original_native_safety_audit_completed")
               and then Text (History, History.Root, "invocation") = Text (Doc, Prior, "invocation")
               and then Text (History, History.Root, "audit_sha256") = Text (Doc, Prior, "audit_sha256"),
               "B08 requires the completed A16 safety audit");
      Owners := Value (Doc, Doc.Root, "owners", D.Object_Value);
      QM := Value (Doc, Owners, "quality_manager", D.Object_Value);
      Parse (Artifacts & Text (Doc, QM, "directory") & "/receipt.json", Coordinator);
      for Key of Model_Runner.Framework.Name_Lists.Vector'
        (["actual_separate_process_writer_exclusion_all_owners", "simultaneous_four_authoritative_holds_five_contracts",
          "summary_dto_bound_to_real_assessment_hold", "last_owner_identity_and_active_writer_refusals_unwind_holds",
          "all_unrelated_state_preserved_on_acquisition_failure",
          "missing_unsupported_and_unresolved_owner_state_refused",
          "complete_bounded_journal_scan_includes_needs_intervention",
          "no_creation_migration_recovery_or_authority_grants"])
      loop
         Require (Flag (Coordinator, Coordinator.Root, Key), "missing B08 contract check: " & Key);
      end loop;
      for Index in 1 .. Doc.Length (Owners) loop
         Check_Owner (Doc, Doc.Name (Owners, Index), Doc.Member (Owners, Doc.Name (Owners, Index)), Coordinator);
      end loop;
      return (To_Unbounded_String (Text (Doc, QM, "revision")),
              To_Unbounded_String (Text (Doc, QM, "manifest_sha256")),
              To_Unbounded_String (Text (Doc, QM, "source_fingerprint")));
   end Verify;

   procedure Verify_Audit (Proof, Expected_SHA256 : String) is
      Document : constant String := Read (Audit_Path);
      Lower : constant String := Ada.Characters.Handling.To_Lower (Document);
      Doc : D.Document;
      Owners : D.Node;
      procedure Contains (Item : String) is
      begin
         Require (Ada.Strings.Fixed.Index (Lower, Item) > 0, "missing snapshot audit binding: " & Item);
      end Contains;
   begin
      Require (Model_Runner.Framework.Lines_Of (Document).Contains (Binding_Line), "missing B08 audit binding line");
      for Word of Model_Runner.Framework.Name_Lists.Vector'
        (["read-only", "writer", "journal", "summary", "uuid", "real", "simulated", "sha-256"])
      loop
         Contains (Word);
      end loop;
      Read_Proof (Proof, Expected_SHA256, Doc);
      Owners := Value (Doc, Doc.Root, "owners", D.Object_Value);
      for Index in 1 .. Doc.Length (Owners) loop
         declare
            Owner : constant String := Doc.Name (Owners, Index);
            Node : constant D.Node := Doc.Member (Owners, Owner);
            Fraction : constant String :=
              Ada.Strings.Fixed.Trim (Number (Doc, Node, "covered")'Image, Ada.Strings.Both)
              & "/" & Ada.Strings.Fixed.Trim (Number (Doc, Node, "total")'Image, Ada.Strings.Both);
            Matched : Boolean := False;
         begin
            for Line of Model_Runner.Framework.Lines_Of (Lower) loop
               if Ada.Strings.Fixed.Index (Line, Owner) > 0
                 and then Ada.Strings.Fixed.Index (Line, Text (Doc, Node, "revision")) > 0
                 and then Ada.Strings.Fixed.Index (Line, Text (Doc, Node, "manifest_sha256")) > 0
                 and then Ada.Strings.Fixed.Index (Line, Fraction) > 0
               then
                  Matched := True;
                  exit;
               end if;
            end loop;
            Require (Matched, "missing or mismatched snapshot audit row: " & Owner);
         end;
      end loop;
      declare
         Checked : constant Binding := Verify (Proof, Expected_SHA256);
      begin
         Contains (To_String (Checked.Source_Fingerprint));
      end;
   end Verify_Audit;
end Phase12_Snapshot;
