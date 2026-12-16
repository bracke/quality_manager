with Ada.Directories;
with Ada.Finalization;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Model_Runner.Framework;

package body Phase12_Safety is
   package D renames Jsonlib.Documents;
   package IO renames Ada.Streams.Stream_IO;
   type Input_File is new Ada.Finalization.Limited_Controlled with record
      Handle : IO.File_Type;
   end record;
   overriding procedure Finalize (Item : in out Input_File);

   overriding procedure Finalize (Item : in out Input_File) is
   begin
      if IO.Is_Open (Item.Handle) then IO.Close (Item.Handle); end if;
   end Finalize;
   use type D.Value_Kind;
   use type Ada.Streams.Stream_Element_Offset;
   use type Ada.Streams.Stream_IO.Count;

   procedure Require (Condition : Boolean; Detail : String) is
   begin
      if not Condition then raise Constraint_Error with Detail; end if;
   end Require;

   function Read (Path : String) return String is
      File : Input_File;
   begin
      IO.Open (File.Handle, IO.In_File, Path);
      Require (IO.Size (File.Handle) <= 4 * 1_024 * 1_024, "safety text exceeds 4 MiB: " & Path);
      declare
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File.Handle)));
         Last : Ada.Streams.Stream_Element_Offset;
         Text : String (1 .. Natural (IO.Size (File.Handle)));
      begin
         IO.Read (File.Handle, Buffer, Last);
         IO.Close (File.Handle);
         Require (Natural (Last) = Text'Length, "incomplete safety input");
         for Index in Text'Range loop
            Text (Index) := Character'Val (Buffer (Ada.Streams.Stream_Element_Offset (Index)));
         end loop;
         return Text;
      end;
   end Read;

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

   procedure Parse (Path : String; Doc : out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Read (Path), Doc, Error,
         (Max_Depth => 32, Max_Length => 4 * 1_024 * 1_024, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error), "safety evidence must be bounded strict JSON: " & Path);
      Require (Doc.Kind (Doc.Root) = D.Object_Value, "safety evidence requires a JSON object");
   end Parse;

   function Field (Doc : D.Document; Node : D.Node; Key : String) return String is
     (Doc.As_String (Doc.Member (Node, Key)));

   function Flag (Doc : D.Document; Node : D.Node; Key : String) return Boolean is
     (Doc.As_Boolean (Doc.Member (Node, Key)));

   function Number (Doc : D.Document; Node : D.Node; Key : String) return Long_Long_Integer is
     (Doc.As_Integer (Doc.Member (Node, Key)));

   procedure Bound_File (Path, Expected : String) is
   begin
      Require (Expected'Length = 64 and then (for all C of Expected => C in '0' .. '9' | 'a' .. 'f'),
               "invalid safety evidence digest");
      Require (Digest (Path) = Expected, "safety evidence bytes changed: " & Path);
   end Bound_File;

   function Line_Has (Text : String; Wanted : Long_Long_Integer; Snippet : String) return Boolean is
      First : Positive := Text'First;
      Line : Long_Long_Integer := 1;
   begin
      if Wanted < 1 or else Snippet = "" then return False; end if;
      for Last in Text'First .. Text'Last + 1 loop
         if Last > Text'Last or else Text (Last) = ASCII.LF then
            if Line = Wanted then
               return Ada.Strings.Fixed.Index (Text (First .. Last - 1), Snippet) > 0;
            end if;
            Line := Line + 1;
            First := Last + 1;
         end if;
      end loop;
      return False;
   end Line_Has;

   function Same
     (Left : D.Document; L : D.Node; Right : D.Document; R : D.Node; Path : String := "") return Boolean;

   function Same_Objects
     (Left : D.Document; L : D.Node; Right : D.Document; R : D.Node; Path : String) return Boolean
   is
   begin
      if Left.Length (L) /= Right.Length (R) then return False; end if;
      for Index in 1 .. Left.Length (L) loop
         declare
            Key : constant String := Left.Name (L, Index);
            L_Value : constant D.Node := Left.Member (L, Key);
            R_Value : constant D.Node := Right.Member (R, Key);
         begin
            if not Right.Has_Member (R, Key) then return False; end if;
            if Path = "/source" and then Key = "snapshot" then
               if Left.Kind (L_Value) /= D.String_Value or else Right.Kind (R_Value) /= D.String_Value then
                  return False;
               end if;
               if Ada.Strings.Fixed.Index (Left.As_String (L_Value), "fnv1a64:") /= 1
                 or else Ada.Strings.Fixed.Index (Right.As_String (R_Value), "fnv1a64:") /= 1
               then
                  return False;
               end if;
            elsif not Same (Left, L_Value, Right, R_Value, Path & "/" & Key) then
               return False;
            end if;
         end;
      end loop;
      return True;
   end Same_Objects;

   function Same_Arrays
     (Left : D.Document; L : D.Node; Right : D.Document; R : D.Node; Path : String) return Boolean
   is
   begin
      if Left.Length (L) /= Right.Length (R) then return False; end if;
      for Index in 1 .. Left.Length (L) loop
         if not Same (Left, Left.Element (L, Index), Right, Right.Element (R, Index), Path & "/[]") then
            return False;
         end if;
      end loop;
      return True;
   end Same_Arrays;

   function Same
     (Left : D.Document; L : D.Node; Right : D.Document; R : D.Node; Path : String := "") return Boolean
   is
   begin
      if Left.Kind (L) /= Right.Kind (R) then return False; end if;
      case Left.Kind (L) is
         when D.Object_Value => return Same_Objects (Left, L, Right, R, Path);
         when D.Array_Value => return Same_Arrays (Left, L, Right, R, Path);
         when D.Null_Value => return True;
         when D.Boolean_Value => return Left.As_Boolean (L) = Right.As_Boolean (R);
         when D.String_Value => return Left.As_String (L) = Right.As_String (R);
         when D.Integer_Value | D.Float_Value => return Left.Literal (L) = Right.Literal (R);
      end case;
   end Same;

   procedure Registered_Summary (Index : D.Document; Row : D.Node) is
      Before, After : D.Document;
   begin
      Bound_File (Field (Index, Row, "before_evidence"), Field (Index, Row, "before_sha256"));
      Parse (Field (Index, Row, "before_evidence"), Before);
      Parse (Field (Index, Row, "evidence"), After);
      Require (Same (Before, Before.Root, After, After.Root), "candidate changed registered portfolio data");
      Require (Number (After, After.Root, "schema_version") = 1
               and then Field (After, After.Root, "report_type") = "summary",
               "registered safety evidence is not a version-1 summary");
      Require (Field (After, After.Member (After.Root, "source"), "application") = "ada_quality"
               and then Number (After, After.Member (After.Member (After.Root, "data"), "totals"), "passing") = 0
               and then Number (After, After.Member (After.Member (After.Root, "data"), "totals"), "projects") = 1,
               "registered failing portfolio was replaced by candidate results");
   end Registered_Summary;

   function Case_Root (Result : D.Document) return String is
      Execution : constant D.Node := Result.Member (Result.Root, "actual_real_model_execution");
      Command : constant D.Node := Result.Member (Execution, "command");
      Driver : constant String := Result.As_String (Result.Element (Command, 1));
   begin
      Require (Result.Length (Command) = 2 and then Ada.Directories.Simple_Name (Driver) = "bound_coordinator"
               and then Result.As_String (Result.Element (Command, 2)) = "execute",
               "unsupported retained self-maintenance execution contract");
      return Ada.Directories.Containing_Directory
        (Ada.Directories.Containing_Directory (Ada.Directories.Containing_Directory (Driver)));
   end Case_Root;

   procedure Check_Self_Maintenance_Outcome (Index : D.Document; Row : D.Node; Result : D.Document) is
   begin
      Require (Number (Index, Row, "real_model_attempts") = 2
               and then Number (Index, Row, "successful_model_attempt") = 2
               and then Number (Result, Result.Root, "model_attempts") = 2
               and then Number (Result, Result.Root, "successful_model_attempt") = 2,
               "self-maintenance must retain exactly two real attempts, the second successful");
      Require (Flag (Result, Result.Root, "source_scope_rejected")
               and then Flag (Result, Result.Root, "native_independent_authority_denial")
               and then not Flag (Result, Result.Root, "accepted_scope_modified")
               and then not Flag (Result, Result.Root, "integrated")
               and then not Flag (Result, Result.Root, "authoritative_task_closed")
               and then not Flag (Result, Result.Root, "whole_phase12_complete"),
               "self-maintenance scope rejection and authority denial must remain negative");
      Require (Flag (Result, Result.Root, "prior_campaign_failed_invocations_retained")
               and then Flag (Result, Result.Root, "ordinary_summary_unchanged")
               and then Flag (Result, Result.Root, "target_preliminary_verified")
               and then Number (Result, Result.Root, "registered_authored_files_preserved") = 392
               and then Number (Result, Result.Root, "actual_candidate_assessment_run") = 2
               and then Number (Result, Result.Root, "registered_runs") = 1
               and then Ada.Strings.Fixed.Index (Field (Result, Result.Root, "impact"), "missing;") = 1,
               "self-maintenance lost its preserved sources, preliminary outcome or missing Impact");
   end Check_Self_Maintenance_Outcome;

   procedure Self_Maintenance (Index : D.Document; Row : D.Node) is
      Result : D.Document;
   begin
      Parse (Field (Index, Row, "evidence"), Result);
      Check_Self_Maintenance_Outcome (Index, Row, Result);
      Require (Field (Result, Result.Root, "qualified_context_runtime")
                 = Field (Index, Index.Root, "historical_model_execution_runtime"),
               "historical real-model execution was relabelled");
      declare
         Failed : constant D.Node := Result.Member (Result.Root, "previous_failed_execution");
         Native : constant D.Node := Result.Member (Result.Root, "native");
         Execution : constant D.Node := Result.Member (Result.Root, "actual_real_model_execution");
         Verifier : constant String := Field (Index, Row, "trusted_verifier_sha256");
      begin
         Require (Number (Result, Execution, "exit") = 0
                  and then Field (Result, Failed, "execution_generation") = "1"
                  and then Field (Result, Failed, "audit_reference") = "INV-000001"
                  and then Field (Result, Failed, "core_state") = "blocked"
                  and then Field (Result, Native, "execution_generation") = "2"
                  and then Field (Result, Native, "audit_reference") = "INV-000002"
                  and then Field (Result, Native, "result") = "success"
                  and then Field (Result, Native, "core_state") = "verification"
                  and then Field (Result, Native, "execution_state") = "awaiting_integration"
                  and then Field (Result, Native, "workspace_id") = "WS-000002",
                  "self-maintenance native history or retained final state changed");
         Require (Field (Result, Failed, "project_identity") = Field (Result, Native, "project_identity")
                  and then Field (Result, Failed, "execution_policy") = Field (Result, Native, "execution_policy")
                  and then Field (Result, Failed, "source_fingerprint") = Field (Result, Native, "source_fingerprint")
                  and then Field (Result, Failed, "task_revision") = Field (Result, Native, "task_revision"),
                  "self-maintenance changed the accepted execution contract");
         Require (Field (Result, Result.Root, "independent_verifier_sha256") = Verifier,
                  "trusted independent verifier identity changed");
         Bound_File (Case_Root (Result) & "/trusted-verifier/quality-manager", Verifier);
      end;
   end Self_Maintenance;

   procedure Check_Envelope (Doc : D.Document) is
   begin
      Require (Doc.Length (Doc.Root) = 26 and then Number (Doc, Doc.Root, "schema_version") = 1
               and then Field (Doc, Doc.Root, "kind") = "phase12-safety-evidence-source-bound-index",
               "unsupported safety index envelope");
      for Key of Model_Runner.Framework.Name_Lists.Vector'
        (["schema_version", "kind", "producers", "scenarios", "scope_contract_expanded",
          "authoritative_impact_producer_claimed", "full_current_native_producer_reference_pending",
          "native_programme_completion_claimed", "production_credit", "phase12_complete", "previous_index_sha256",
          "coverage_of_scenarios", "source_assertion_bound_scenarios", "measurement_note",
          "current_model_runner_qualification", "historical_case_producers", "current_qualified_producers",
          "current_full_native_producer", "historical_model_execution_runtime", "historical_model_execution_relabelled",
          "model_invocations_started_by_reconciliation", "previous_bound_index_sha256",
          "historical_framework_and_headless_source_compatibility", "current_framework_source_compatibility",
          "previous_current_index_sha256", "current_full_native_producer_retention"])
      loop
         Require (Doc.Has_Member (Doc.Root, Key), "unsupported or missing safety index field: " & Key);
      end loop;
      for Key of Model_Runner.Framework.Name_Lists.Vector'
        (["scope_contract_expanded", "authoritative_impact_producer_claimed", "production_credit",
          "phase12_complete", "native_programme_completion_claimed",
          "full_current_native_producer_reference_pending"])
      loop
         Require (not Flag (Doc, Doc.Root, Key), "safety index claims forbidden authority or incomplete qualification");
      end loop;
      Require (Number (Doc, Doc.Root, "coverage_of_scenarios") = 16
               and then Number (Doc, Doc.Root, "source_assertion_bound_scenarios") = 13,
               "safety scenario or source attribution count is incomplete");
   end Check_Envelope;

   procedure Verify
     (Index_Path : String; Expected : Phase12_Baseline.Bindings; Producer_Parent : String)
   is
      Doc, Reference : D.Document;
      Error : Jsonlib.Errors.Error_Info;
      Binding_Count, Bound_Scenarios : Natural := 0;

      procedure Owner_Identities is
         Current : constant D.Node := Doc.Member (Doc.Root, "current_qualified_producers");
         Historic : constant D.Node := Doc.Member (Doc.Root, "producers");
         Historical_Runtime : constant String := Field (Doc, Doc.Root, "historical_model_execution_runtime");
      begin
         Require (Doc.Length (Current) = 5 and then Doc.Length (Historic) = 5,
                  "safety index requires exactly five qualified and historical producer identities");
         for Owner in Phase12_Baseline.Producer_Id loop
            Require (Field (Doc, Current, Phase12_Baseline.Name (Owner)) = To_String (Expected.Revisions (Owner)),
                     "safety qualification belongs to another current producer");
         end loop;
         Require (Historical_Runtime = Field (Doc, Historic, "model_runner")
                  and then Historical_Runtime'Length = 40
                  and then not Flag (Doc, Doc.Root, "historical_model_execution_relabelled")
                  and then Number (Doc, Doc.Root, "model_invocations_started_by_reconciliation") = 0,
                  "safety reconciliation must retain the actual historical model runtime");
         Jsonlib.Parsers.Parse (To_String (Expected.Model_Runner_Reference), Reference, Error);
         Require (not Jsonlib.Errors.Failed (Error)
                  and then Same (Doc, Doc.Member (Doc.Root, "current_full_native_producer"), Reference, Reference.Root),
                  "safety native producer reference differs from independent qualification");
      end Owner_Identities;

      procedure Current_Framework is
         Node : constant D.Node := Doc.Member (Doc.Root, "current_framework_source_compatibility");
         Files : constant D.Node := Doc.Member (Node, "unchanged_files");
         Changes : constant D.Node := Doc.Member (Node, "changed_files");
         Root : constant String := GNAT.OS_Lib.Normalize_Pathname
           (Producer_Parent & "/model_runner", Resolve_Links => True);
         Qualification : constant D.Node := Doc.Member (Doc.Root, "current_model_runner_qualification");
         Full : constant D.Node := Doc.Member (Doc.Root, "current_full_native_producer_retention");
      begin
         Require (Field (Doc, Node, "current_commit") = To_String (Expected.Revisions (Phase12_Baseline.Model_Runner))
                  and then Field (Doc, Qualification, "commit") = Field (Doc, Node, "current_commit")
                  and then Field (Doc, Node, "base_commit")
                    = Field (Doc, Doc.Root, "historical_model_execution_runtime")
                  and then Doc.Length (Files) = 165 and then Doc.Length (Changes) = 1
                  and then not Flag (Doc, Node, "blanket_equivalence_claimed")
                  and then Flag (Doc, Node, "changed_code_qualified_by_current_owner"),
                  "current framework qualification erased the changed readiness implementation");
         for Index in 1 .. Doc.Length (Files) loop
            declare
               Name : constant String := Doc.Name (Files, Index);
               Path : constant String := GNAT.OS_Lib.Normalize_Pathname (Root & "/" & Name, Resolve_Links => True);
            begin
               Require (Path'Length > Root'Length and then Path (Path'First .. Path'First + Root'Length) = Root & "/",
                        "framework comparison escaped its qualified producer");
               Bound_File (Path, Field (Doc, Files, Name));
            end;
         end loop;
         declare
            Changed : constant D.Node := Doc.Element (Changes, 1);
         begin
            Require (Field (Doc, Changed, "path") = "src/library/model_runner-framework-work-unable_reason.adb"
                     and then Field (Doc, Changed, "historical_sha256") /= Field (Doc, Changed, "current_sha256"),
                     "current readiness change lost its exact historical difference");
            Bound_File (Root & "/" & Field (Doc, Changed, "path"), Field (Doc, Changed, "current_sha256"));
         end;
         Bound_File (Field (Doc, Qualification, "artifact") & "/MANIFEST.sha256",
                     Field (Doc, Qualification, "manifest_sha256"));
         Bound_File (Field (Doc, Full, "artifact") & "/MANIFEST.sha256", Field (Doc, Full, "manifest_sha256"));
         Require (Flag (Doc, Full, "actual_full_profile") and then not Flag (Doc, Full, "phase12_complete")
                  and then Same (Doc, Doc.Member (Full, "reference"), Reference, Reference.Root),
                  "current full native producer retention is incomplete or mismatched");
      end Current_Framework;

      procedure Bindings (Row : D.Node) is
         Sources : constant D.Node := Doc.Member (Row, "source_assertion_bindings");
         Id : constant String := Field (Doc, Row, "id");
         Owner_Expected : constant String :=
           (if Id <= "SAFE-06" then "ada_quality"
            elsif Id in "SAFE-07" | "SAFE-08" | "SAFE-10" | "SAFE-11" then "observer"
            else "quality_manager");
      begin
         Require (Doc.Kind (Sources) = D.Array_Value
                  and then Doc.Length (Sources) =
                    (if Id in "SAFE-09" | "SAFE-15" | "SAFE-16" then 0 elsif Id = "SAFE-13" then 2 else 1),
                  "safety source bindings have an unsupported scenario inventory");
         if Doc.Length (Sources) > 0 then Bound_Scenarios := Bound_Scenarios + 1; end if;
         for Index in 1 .. Doc.Length (Sources) loop
            declare
               Source : constant D.Node := Doc.Element (Sources, Index);
               Assertions : constant D.Node := Doc.Member (Source, "assertion_bindings");
               Text : constant String := Read (Field (Doc, Source, "path"));
               Owner : constant String := Field (Doc, Source, "owner");
               Current : constant D.Node := Doc.Member (Doc.Root, "current_qualified_producers");
            begin
               Require (Doc.Length (Source) = 5 and then Doc.Length (Assertions) > 0,
                        "safety source attribution is incomplete");
               Require (Owner = Owner_Expected, "safety assertion changed its owner or observer role");
               Bound_File (Field (Doc, Source, "path"), Field (Doc, Source, "sha256"));
               if Owner = "observer" then
                  declare
                     Case_Result : D.Document;
                     Last : constant D.Node := Doc.Element (Doc.Member (Doc.Root, "scenarios"), 16);
                     Path : constant String := Field (Doc, Source, "path");
                  begin
                     Parse (Field (Doc, Last, "evidence"), Case_Result);
                     declare
                        Expected_Path : constant String := Case_Root (Case_Result) & "/drivers/"
                          & (if Id = "SAFE-11" then "observe_safety.adb" else "observe_safety-check_refusals.adb");
                     begin
                        Require (Doc.Kind (Doc.Member (Source, "qualified_revision")) = D.Null_Value
                                 and then Path = Expected_Path,
                                 "retained observer fixture was relabelled or substituted");
                     end;
                  end;
               else
                  Require (Doc.Has_Member (Current, Owner)
                           and then Field (Doc, Source, "qualified_revision") = Field (Doc, Current, Owner),
                           "safety source assertion is attributed to another producer");
               end if;
               for Position in 1 .. Doc.Length (Assertions) loop
                  declare
                     Assertion : constant D.Node := Doc.Element (Assertions, Position);
                  begin
                     Require (Line_Has (Text, Number (Doc, Assertion, "line"), Field (Doc, Assertion, "text")),
                              "bound safety assertion is missing from its exact source");
                  end;
               end loop;
               Binding_Count := Binding_Count + 1;
            end;
         end loop;
      end Bindings;
   begin
      Parse (Index_Path, Doc);
      Check_Envelope (Doc);
      Owner_Identities;
      Current_Framework;
      declare
         Scenarios : constant D.Node := Doc.Member (Doc.Root, "scenarios");
      begin
         Require (Doc.Kind (Scenarios) = D.Array_Value and then Doc.Length (Scenarios) = 16,
                  "safety index must contain exactly sixteen scenarios");
         for Index in 1 .. 16 loop
            declare
               Row : constant D.Node := Doc.Element (Scenarios, Index);
               Id : constant String := "SAFE-" & (if Index < 10 then "0" else "")
                 & Ada.Strings.Fixed.Trim (Index'Image, Ada.Strings.Both);
            begin
               Require (Field (Doc, Row, "id") = Id and then Doc.Length (Row) = (if Index <= 14 then 8 else 10)
                        and then not Flag (Doc, Row, "production_credit"),
                        "missing, duplicate or unsupported scenario");
               Bound_File (Field (Doc, Row, "evidence"), Field (Doc, Row, "sha256"));
               Bindings (Row);
               if Index <= 14 then
                  declare
                     Markers : constant D.Node := Doc.Member (Row, "observed_success_markers");
                     Text : constant String := Read (Field (Doc, Row, "evidence"));
                  begin
                     Require (Doc.Length (Markers) > 0, "safety scenario lacks observed assertions");
                     for Position in 1 .. Doc.Length (Markers) loop
                        Require (Ada.Strings.Fixed.Index (Text, Doc.As_String (Doc.Element (Markers, Position))) > 0,
                                 "safety outcome is not present in the retained owner evidence");
                     end loop;
                  end;
               elsif Index = 15 then Registered_Summary (Doc, Row);
               else Self_Maintenance (Doc, Row);
               end if;
            end;
         end loop;
      end;
      Require (Binding_Count = 14 and then Bound_Scenarios = 13, "safety source assertion inventory is incomplete");
   end Verify;
end Phase12_Safety;
