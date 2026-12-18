with Ada.Command_Line;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.OS_Lib;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Model_Runner.Errors;
with Model_Runner.Framework.Configurations;
with Model_Runner.Framework.Consistency;
with Model_Runner.Framework.Execution;
with Model_Runner.Framework.Git;
with Model_Runner.Framework.Intent;
with Model_Runner.Framework.Records;
with Model_Runner.Framework.Repository;
with Model_Runner.Framework.Results;
with Model_Runner.Framework.Stores;
with Model_Runner.Framework.Tasks;
with Model_Runner.Framework.Templates;
with Model_Runner.Framework.Transitions;
with Model_Runner.Framework.Verification;
with Version.Refs;
with Version.Repository;
with Version.Ignore;
with Version.Staging;
with Phase12_Baseline;
with Phase12_Safety;
with Phase12_Config;
with Phase12_Deployment;
with Phase12_Installation;
with Phase12_Service;
with Phase12_Discovery;
with Phase12_Initialization;
with Phase12_Onboarding;
with Phase12_Snapshot;

--  Registers programme definitions and runs producer-owned checks through public native APIs.
procedure Phase12_Native is
   package E renames Model_Runner.Errors;
   package F renames Model_Runner.Framework;
   package D renames Jsonlib.Documents;
   use type Ada.Streams.Stream_IO.Count;
   use type Ada.Containers.Count_Type;
   use type D.Value_Kind;
   package Maps is new Ada.Containers.Indefinite_Ordered_Maps (String, String);
   package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
   Document : D.Document;
   Task_Nodes, Requirement_Nodes : D.Node;
   Native : F.Stores.Store;
   Task_Ids, Requirement_Ids : Maps.Map;
   Status : E.Error_Info;
   Receipt_Command_Handled : Boolean;
   Catalogue_Check : constant String := "catalog: tools/bin/phase12_native check docs/phase12/task-catalog.json";
   Acceptance_Profile : constant String := Catalogue_Check &
     "; registration[timeout=1800, keep=summary]: tests/bin/phase12_native_tests";
   Catalogue_Gates : constant String := "verification" & ASCII.LF & "children" & ASCII.LF &
     "no_blocking_issue" & ASCII.LF & "integration";
   Programme_Gates : constant String := Catalogue_Gates & ASCII.LF & "implementation_present" & ASCII.LF &
     "traceability_sufficient" & ASCII.LF & "documentation_current";
   Producer_Profile : constant String := "phase12_baseline";
   Baseline_Kind : constant String := "phase12_baseline_audit";
   Config_Id : constant String := "TASK-12B-01";
   Config_Kind : constant String := "phase12_config_audit";
   Config_Document : constant String := "docs/phase12/production-config-audit.md";
   Config_Proof : constant String := "docs/phase12/production-config-proof.json";
   Deployment_Id : constant String := "TASK-12B-02";
   Deployment_Kind : constant String := "phase12_deployment_audit";
   Deployment_Document : constant String := "docs/phase12/deployment-inspection-audit.md";
   Deployment_Proof : constant String := "docs/phase12/deployment-inspection-proof.json";
   Installation_Id : constant String := "TASK-12B-03";
   Installation_Kind : constant String := "phase12_installation_audit";
   Installation_Document : constant String := "docs/phase12/deployment-application-audit.md";
   Installation_Proof : constant String := "docs/phase12/deployment-application-proof.json";
   Service_Id : constant String := "TASK-12B-04";
   Service_Kind : constant String := "phase12_service_audit";
   Service_Document : constant String := "docs/phase12/deployment-service-audit.md";
   Service_Proof : constant String := "docs/phase12/deployment-service-proof.json";
   Discovery_Id : constant String := "TASK-12B-05";
   Discovery_Kind : constant String := "phase12_discovery_audit";
   Discovery_Document : constant String := "docs/phase12/authoritative-discovery-audit.md";
   Discovery_Proof : constant String := "docs/phase12/authoritative-discovery-proof.json";
   Initialization_Id : constant String := "TASK-12B-06";
   Initialization_Kind : constant String := "phase12_initialization_audit";
   Initialization_Document : constant String := "docs/phase12/native-initialization-audit.md";
   Initialization_Proof : constant String := "docs/phase12/native-initialization-proof.json";
   Onboarding_Id : constant String := "TASK-12B-07";
   Onboarding_Kind : constant String := "phase12_onboarding_audit";
   Onboarding_Document : constant String := "docs/phase12/native-onboarding-audit.md";
   Onboarding_Proof : constant String := "docs/phase12/native-onboarding-proof.json";
   Snapshot_Id : constant String := "TASK-12B-08";
   Snapshot_Kind : constant String := "phase12_snapshot_audit";
   Snapshot_Document : constant String := "docs/phase12/native-snapshot-audit.md";
   Snapshot_Proof : constant String := "docs/phase12/native-snapshot-proof.json";
   Safety_Id : constant String := "TASK-12A-16";
   Safety_Kind : constant String := "phase12_safety_audit";
   Safety_Document : constant String := "docs/phase12/safety-audit.md";
   Safety_Index : constant String := "docs/phase12/safety-index.json";
   Safety_Inventory : constant String := "docs/phase12/safety-evidence.sha256";
   Producer_Command : constant String :=
     "alr exec -- env MR_EXPECT_DEVICE=1 " &
     "MODEL_RUNNER_INKLING_REFERENCE_GPU=1 tools/bin/check_all";
   Producer_Definition : constant String := "release[timeout=7200, keep=whole]: " & Producer_Command;
   Legacy_Producer_Definition : constant String := "release[timeout=7200, keep=summary]: " & Producer_Command;

   function Read_Text (Path : String) return String is
      package IO renames Ada.Streams.Stream_IO;
      File : IO.File_Type;
   begin
      IO.Open (File, IO.In_File, Path);
      if IO.Size (File) > 4 * 1_024 * 1_024 then raise Constraint_Error with "input exceeds 4 MiB"; end if;
      declare
         Data : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File)));
         Last : Ada.Streams.Stream_Element_Offset;
         Text : String (1 .. Natural (IO.Size (File)));
      begin
         IO.Read (File, Data, Last);
         IO.Close (File);
         if Natural (Last) /= Text'Length then raise Constraint_Error with "incomplete input"; end if;
         for Index in Text'Range loop
            Text (Index) := Character'Val (Data (Ada.Streams.Stream_Element_Offset (Index)));
         end loop;
         return Text;
      end;
   exception
      when others =>
         if IO.Is_Open (File) then IO.Close (File); end if;
         raise;
   end Read_Text;

   procedure Check (Condition : Boolean; Message : String) is
   begin
      if not Condition then raise Constraint_Error with Message; end if;
   end Check;

   procedure Must (Where : String) is
   begin
      Check (E.Is_Ok (Status), Where & ": " & E.Error_Code'Image (Status.Code)
             & " " & E.Text_Of (Status, "name") & " " & E.Text_Of (Status, "detail")
             & " " & E.Text_Of (Status, "expected") & " " & E.Text_Of (Status, "value"));
   end Must;

   procedure Stable_Producer_Environment is
      Alr : GNAT.OS_Lib.String_Access := GNAT.OS_Lib.Locate_Exec_On_Path ("alr");
      Original : constant String := Ada.Environment_Variables.Value ("PATH", "");
      Paths : F.Name_Lists.Vector;
      Joined : Unbounded_String;
      Leading_Toolchains : Boolean := True;

      function Alire_Toolchain_Bin (Path : String) return Boolean is
         Marker : constant String := "/alire/toolchains/";
         At_Marker : constant Natural := Ada.Strings.Fixed.Index (Path, Marker);
      begin
         if At_Marker = 0 or else Path'Length < Marker'Length + 5
           or else Path (Path'Last - 3 .. Path'Last) /= "/bin"
         then
            return False;
         end if;
         declare
            Name : constant String := Path (At_Marker + Marker'Length .. Path'Last - 4);
         begin
            return Ada.Strings.Fixed.Index (Name, "/") = 0
              and then (Ada.Strings.Fixed.Index (Name, "gnat_native_") = Name'First
                        or else Ada.Strings.Fixed.Index (Name, "gprbuild_") = Name'First);
         end;
      end Alire_Toolchain_Bin;
      Start : Positive := Original'First;
      use type GNAT.OS_Lib.String_Access;
   begin
      Check (Alr /= null, "producer verification requires Alire on PATH");
      declare
         Directory : constant String := Ada.Directories.Containing_Directory
           (GNAT.OS_Lib.Normalize_Pathname (Alr.all, Resolve_Links => True));
      begin
         Paths.Append (Directory);
         for Index in Original'First .. Original'Last + 1 loop
            if Index > Original'Last or else Original (Index) = ':' then
               declare
                  Path : constant String := Original (Start .. Index - 1);
               begin
                  --  alr exec prepends its selected compiler/build-tool directories. The producer's
                  --  command already selects its pinned tools with alr exec; restore its outer context
                  --  rather than treating those inherited prefixes as a different release environment.
                  if Leading_Toolchains and then Alire_Toolchain_Bin (Path) then
                     null;
                  elsif Path /= "" then
                     Leading_Toolchains := False;
                     if Ada.Strings.Fixed.Index (Path, "/.codex/") = 0
                    and then not Paths.Contains (Path)
                     then
                        Paths.Append (Path);
                     end if;
                  end if;
               end;
               Start := Index + 1;
            end if;
         end loop;
         for Path of Paths loop
            if Length (Joined) > 0 then Append (Joined, ":"); end if;
            Append (Joined, Path);
         end loop;
         Ada.Environment_Variables.Set ("PATH", To_String (Joined));
      end;
      GNAT.OS_Lib.Free (Alr);
   exception
      when others => GNAT.OS_Lib.Free (Alr); raise;
   end Stable_Producer_Environment;

   function Field (Parent : D.Node; Name : String) return String is
     (Document.As_String (Document.Member (Parent, Name)));

   function Encoded (Parent : D.Node; Name : String) return String is
     (Jsonlib.Serializers.To_String (Document, Document.Member (Parent, Name), (Sort_Members => True, others => <>)));

   function Task_Field (Value : F.Records.Item; Name : String) return String is
     (F.Records.Get (Value, (if F.Tasks.Is_Core_Field (Name) then Name else "field." & Name)));

   function Canonical_Set (Value : String) return String is
      Items : Sets.Set;
      Start : Positive := Value'First;
      Text : Unbounded_String;
   begin
      for Index in Value'First .. Value'Last + 1 loop
         if Index > Value'Last or else Value (Index) in ',' | ASCII.LF then
            declare
               Item : constant String := Ada.Strings.Fixed.Trim (Value (Start .. Index - 1), Ada.Strings.Both);
            begin
               if Item /= "" then Items.Include (Item); end if;
            end;
            Start := Index + 1;
         end if;
      end loop;
      for Item of Items loop
         if Length (Text) > 0 then Append (Text, ASCII.LF); end if;
         Append (Text, Item);
      end loop;
      return To_String (Text);
   end Canonical_Set;

   procedure Validate (Path : String) is
      Error : Jsonlib.Errors.Error_Info;
      Task_Keys, Requirement_Keys, Served, Active, Done : Sets.Set;
      Nodes : Maps.Map;
      procedure Visit (Id : String) is
         Dependencies : D.Node;
      begin
         if Done.Contains (Id) then return; end if;
         Check (not Active.Contains (Id), "dependency cycle: " & Id);
         Active.Insert (Id);
         Dependencies := Document.Member (Document.Element (Task_Nodes, Positive'Value (Nodes (Id))), "dependencies");
         for Index in 1 .. Document.Length (Dependencies) loop
            declare
               Other : constant String := Document.As_String (Document.Element (Dependencies, Index));
            begin
               Check (Task_Keys.Contains (Other), "unknown dependency: " & Other);
               Visit (Other);
            end;
         end loop;
         Active.Delete (Id);
         Done.Insert (Id);
      end Visit;
   begin
      Jsonlib.Parsers.Parse
        (Read_Text (Path), Document, Error, (Max_Depth => 32, Max_Length => 4 * 1_024 * 1_024,
                                            Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Check (not Jsonlib.Errors.Failed (Error), "catalogue is not strict JSON");
      Check (Document.As_Integer (Document.Member (Document.Root, "schema_version")) = 1,
             "unsupported catalogue schema");
      Check (Field (Document.Root, "kind") = "phase12-task-catalog", "wrong catalogue discriminator");
      Check (Field (Document.Root, "threshold_approval") = "approved",
             "production thresholds are not the operator-approved contract");
      Check (Document.Length (Document.Root) = 7
             and then Document.As_Integer (Document.Member (Document.Root, "task_count")) = 94,
             "unknown catalogue fields or incorrect task count");
      Task_Nodes := Document.Member (Document.Root, "tasks");
      Requirement_Nodes := Document.Member (Document.Root, "requirements");
      Check (Document.Kind (Task_Nodes) = D.Array_Value and then Document.Kind (Requirement_Nodes) = D.Array_Value,
             "tasks and requirements must be arrays");
      Check (Document.Length (Task_Nodes) = 94 and then Document.Length (Requirement_Nodes) = 19,
             "expected 94 tasks and 19 normative requirements");
      for Index in 1 .. Document.Length (Requirement_Nodes) loop
         declare
            Node : constant D.Node := Document.Element (Requirement_Nodes, Index);
            Id : constant String := Field (Node, "id");
         begin
            Check (not Requirement_Keys.Contains (Id), "duplicate requirement: " & Id);
            Check (Field (Node, "text") /= "" and then Field (Node, "criteria") /= "", "empty requirement");
            Check (Field (Node, "approval") =
                   (if Id = "REQ-P12-QUALIFICATION" then "operator_approved" else "implementation_plan"),
                   "unsupported requirement approval authority");
            Requirement_Keys.Insert (Id);
         end;
      end loop;
      for Index in 1 .. Document.Length (Task_Nodes) loop
         declare
            Node : constant D.Node := Document.Element (Task_Nodes, Index);
            Id : constant String := Field (Node, "id");
         begin
            Check (not Task_Keys.Contains (Id), "duplicate task: " & Id);
            Check (Field (Node, "goal") /= "", "empty task objective");
            Task_Keys.Insert (Id);
            Nodes.Insert (Id, Positive'Image (Index));
            for Name of F.Name_Lists.Vector'
              (["repositories", "requirements", "entry_files", "acceptance", "verification"])
            loop
               Check (Document.Length (Document.Member (Node, Name)) > 0, "missing task field: " & Name);
            end loop;
            Check (D.Is_Present (Document.Member (Node, "permissions"))
                   and then D.Is_Present (Document.Member (Node, "evidence")), "missing authority/evidence fields");
            Check (Field (Document.Member (Node, "permissions"), "source_scope") /= "",
                   "missing permitted source scope");
            declare
               Requirements : constant D.Node := Document.Member (Node, "requirements");
            begin
               for Number in 1 .. Document.Length (Requirements) loop
                  Check (Requirement_Keys.Contains (Document.As_String (Document.Element (Requirements, Number))),
                         "task links an unknown requirement");
                  Served.Include (Document.As_String (Document.Element (Requirements, Number)));
               end loop;
            end;
            declare
               Entries : constant D.Node := Document.Member (Node, "entry_files");
            begin
               Check (Document.Length (Entries) <= 64, "entry-file inventory limit exceeded");
               for Number in 1 .. Document.Length (Entries) loop
                  declare
                     Entry_Node : constant D.Node := Document.Element (Entries, Number);
                     Repository : constant String := Field (Entry_Node, "repository");
                     Relative : constant String := Field (Entry_Node, "path");
                  begin
                     Check (Repository in "quality_manager" | "ada_quality" | "improve" |
                            "model_runner" | "ada_quality_summary", "unknown repository owner");
                     Check (F.Templates.Is_Project_Path (Relative), "unsafe entry path");
                     Check (Ada.Directories.Exists ("../" & Repository & "/" & Relative),
                            "missing existing entry file: " & Repository & "/" & Relative);
                  end;
               end loop;
            end;
         end;
      end loop;
      for Id of Task_Keys loop Visit (Id); end loop;
      Check (Served.Length = Requirement_Keys.Length, "every requirement must have an implementation task");
      for Name of F.Name_Lists.Vector'
        (["implementation-plan.md", "requirements.md", "baseline.md", "integration-contracts.md",
          "compatibility-matrix.md", "acceptance-tests.md", "implementation-status.md", "production-qualification.md"])
      loop
         Check (Ada.Directories.Exists ("docs/phase12/" & Name), "missing baseline document: " & Name);
      end loop;
   end Validate;

   procedure Check_Consistency (Registration_Incomplete : Boolean := False) is
      Findings : constant F.Consistency.Finding_List := F.Consistency.Check (Native);
      Valid : Boolean := True;
      use type F.Consistency.Finding_Kind;
   begin
      for Index in 1 .. F.Consistency.Length (Findings) loop
         declare
            Finding : constant F.Consistency.Finding := F.Consistency.Element (Findings, Index);
         begin
            if not Registration_Incomplete or else Finding.Kind /= F.Consistency.Unserved_Requirement then
               Ada.Text_IO.Put_Line
                 (Ada.Text_IO.Standard_Error, F.Consistency.Kind_Word (Finding.Kind) & " " &
                  To_String (Finding.Subject) & ": " & To_String (Finding.Detail));
               Valid := False;
            end if;
         end;
      end loop;
      Check (Valid, "native workflow consistency check failed");
   end Check_Consistency;

   procedure Open_Project (Project, Template_Path : String) is
      Report : F.Stores.Recovery_Report;
   begin
      if F.Stores.Is_Initialized (Project) then
         F.Stores.Open (Native, Project, Report, Status);
      else
         declare
            Template : F.Templates.Template;
            Registry : F.Templates.Registry;
            Composed : F.Templates.Composition;
            Given : F.Configurations.Value_Maps.Map;
            Planned : F.Configurations.Plan;
            Outcome : F.Configurations.Outcome;
         begin
            F.Templates.Parse (Read_Text (Template_Path), Template_Path, Template, Status);
            Must ("parse template");
            F.Templates.Add (Registry, Template);
            F.Templates.Compose (Registry, F.Templates.Id (Template), Composed, Status);
            Must ("compose template");
            F.Configurations.Prepare (Composed, Project, Given, Planned, Status);
            Must ("prepare initialization");
            Check (Planned.Files.Is_Empty and then Planned.Directories.Is_Empty,
                   "workflow initialization may not modify existing project source");
            F.Configurations.Initialize (Native, Project, Planned, Outcome, Status);
            if E.Is_Error (Status) then
               for Finding of Outcome.Findings loop
                  Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Finding);
               end loop;
            end if;
         end;
      end if;
      Must ("open native project");
      declare
         Current : F.Records.Item;
         Changes : F.Configurations.Value_Maps.Map;
         Planned : F.Configurations.Change_Plan;
         Revision : Natural;
         procedure Normalize_Bootstrap_Set (Name, Old, Desired : String) is
            Value : constant String := F.Records.Get (Current, Name);
         begin
            if Canonical_Set (Value) = Canonical_Set (Old) then
               --  Reordering also makes the public change API persist legacy space-separated sets
               --  that it otherwise considers equivalent, although task gates require commas or lines.
               Changes.Include (Name, Canonical_Set (Desired));
            else
               Check (Canonical_Set (Value) = Canonical_Set (Desired), "unexpected programme configuration: " & Name);
            end if;
         end Normalize_Bootstrap_Set;
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read programme configuration");
         if F.Records.Get (Current, "profile.catalog") = Catalogue_Check then
            --  Strengthen the bootstrap profile through a versioned public configuration change.
            --  No arbitrary existing verification profile or source permission is replaced.
            Changes.Include ("profile.catalog", Acceptance_Profile);
         else
            Check (F.Records.Get (Current, "profile.catalog") = Acceptance_Profile,
                   "existing catalogue profile differs; operator reconciliation required");
         end if;
         Normalize_Bootstrap_Set ("set.repository.skip", "obj bin alire .build .model_runner",
                                  "obj" & ASCII.LF & "bin" & ASCII.LF & "alire" & ASCII.LF &
                                  ".build" & ASCII.LF & ".model_runner");
         if F.Records.Get (Current, "set.execution.allowed") = "tools/bin/phase12_native alr git" then
            Changes.Include ("set.execution.allowed", "tools/bin/phase12_native" & ASCII.LF &
                             "tests/bin/phase12_native_tests" & ASCII.LF & "alr" & ASCII.LF & "git");
         else
            Normalize_Bootstrap_Set
              ("set.execution.allowed", "tools/bin/phase12_native tests/bin/phase12_native_tests alr git",
               "tools/bin/phase12_native" & ASCII.LF & "tests/bin/phase12_native_tests" & ASCII.LF &
               "alr" & ASCII.LF & "git");
         end if;
         Normalize_Bootstrap_Set
           ("set.task.gates.phase12_catalog", "verification children no_blocking_issue integration", Catalogue_Gates);
         Normalize_Bootstrap_Set
           ("set.task.gates.phase12_program",
            "verification children no_blocking_issue integration implementation_present" & ASCII.LF &
            "traceability_sufficient documentation_current", Programme_Gates);
         if not Changes.Is_Empty then
            F.Configurations.Plan_Change (Native, Changes, Planned, Status);
            Must ("plan programme configuration correction");
            F.Configurations.Reconfigure (Native, Planned, Revision, Status);
            Must ("record programme configuration correction");
         end if;
         Check (F.Tasks.Gate_Names (Native, "phase12_catalog").Length = 4
                and then F.Tasks.Gate_Names (Native, "phase12_program").Length = 7,
                "programme gates must be separate native gate names");
      end;
      --  An interrupted registration may have accepted requirements before linking their tasks.
      --  All findings, including unserved requirements, are mandatory checks after registration.
      Check_Consistency (Registration_Incomplete => True);
      declare
         Written : Boolean;
      begin
         F.Git.Keep_Policy (Native, Written, Status);
         Must ("native repository policy");
      end;
   end Open_Project;

   --  These tasks already have independently qualified owner implementations. Their native completion
   --  still requires captured audit work and the full programme gates; registration alone certifies nothing.
   function Is_Component_Id (Id : String) return Boolean is
     (Id'Length = 11 and then Id (Id'First .. Id'First + 8) = "TASK-12A-"
      and then (for all C of Id (Id'First + 9 .. Id'Last) => C in '0' .. '9')
      and then Id (Id'First + 9 .. Id'Last) >= "01" and then Id (Id'First + 9 .. Id'Last) <= "15");

   function Component_Kind (Id : String) return String is
   begin
      Check (Is_Component_Id (Id), "component receipt scope is TASK-12A-01 through TASK-12A-15");
      return "phase12_component_audit_" & Id (Id'Last - 1 .. Id'Last);
   end Component_Kind;

   function Component_Document (Id : String) return String is
   begin
      Check (Is_Component_Id (Id), "unsupported component audit document");
      return "docs/phase12/component-audit-" & Id & ".md";
   end Component_Document;

   function Component_Profile_Definition (Settings : F.Records.Item; Id : String) return String is
      Shared : constant String := F.Records.Get (Settings, "profile.phase12_components_frozen");
      Prefix : constant String :=
        "receipts[timeout=600, keep=whole]: tools/bin/phase12_native check-component-evidence '";
      Suffix : constant String := "' docs/phase12/component-proof.json";
      Command : constant String := "check-component-evidence";
      At_Command : constant Natural := Ada.Strings.Fixed.Index (Shared, Command);
   begin
      Check (Shared'Length > Prefix'Length + Suffix'Length
             and then Shared (Shared'First .. Shared'First + Prefix'Length - 1) = Prefix
             and then Shared (Shared'Last - Suffix'Length + 1 .. Shared'Last) = Suffix,
             "component producer verification profile has a different contract");
      return Shared (Shared'First .. At_Command - 1) & "check-component-audit"
        & Shared (At_Command + Command'Length .. Shared'Last) & " " & Id;
   end Component_Profile_Definition;

   procedure Check_Component_Authority (Settings : F.Records.Item; Id : String) is
      Kind : constant String := Component_Kind (Id);
      Prefix : constant String := "map.permission.kind." & Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Kind) = Component_Profile_Definition (Settings, Id),
             "component audit verifier has a different immutable producer binding");
      Check (Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Kind))
               = Canonical_Set (Programme_Gates)
             and then F.Records.Get (Settings, "scalar.task.profile." & Kind) = Kind,
             "component audit must retain all seven gates and its independent profile");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Component_Document (Id)
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Component_Document (Id) & "|docs/phase12/component-proof.json"
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Kind,
             "component audit file and verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off",
                "component audit capability changed: " & Capability);
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Kind) = "project",
             "component audit isolation changed");
   end Check_Component_Authority;

   function Audit_Title (Id : String) return String is
     (Id & ": Audit qualified component receipts");

   procedure Audit_Input (Fields : in out F.Tasks.Field_Map; Id : String) is
   begin
      Check (Is_Component_Id (Id), "unsupported component audit input");
      --  The implementation remains in its owning repository. This separate work is a local audit;
      --  its executable task must not direct a model to those owners' source paths in this workspace.
      Fields.Include ("title", Audit_Title (Id));
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include
        ("entry_files", "[{""path"":""" & Component_Document (Id)
         & """,""repository"":""quality_manager""},{""path"":""docs/phase12/component-proof.json"","
         & """repository"":""quality_manager""}]");
      Fields.Include ("verification", "[""independent frozen producer and captured audit verification""]");
      Fields.Include
        ("evidence", "Record the programme task, five exact producer revisions, the proof's native producer "
         & "verification reference and production limitations. The harness records this audit's execution IDs.");
   end Audit_Input;

   function Safety_Profile_Definition (Settings : F.Records.Item) return String is
      Shared : constant String := F.Records.Get (Settings, "profile.phase12_components_frozen");
      Prefix : constant String :=
        "receipts[timeout=600, keep=whole]: tools/bin/phase12_native check-component-evidence '";
      Suffix : constant String := "' docs/phase12/component-proof.json";
      Command : constant String := "check-component-evidence";
      At_Command : constant Natural := Ada.Strings.Fixed.Index (Shared, Command);
   begin
      Check (Shared'Length > Prefix'Length + Suffix'Length
             and then Shared (Shared'First .. Shared'First + Prefix'Length - 1) = Prefix
             and then Shared (Shared'Last - Suffix'Length + 1 .. Shared'Last) = Suffix,
             "safety verifier requires the independently qualified component producer binding");
      return Shared (Shared'First .. At_Command - 1) & "check-safety-audit"
        & Shared (At_Command + Command'Length .. Shared'Last) & " " & Safety_Index;
   end Safety_Profile_Definition;

   procedure Check_Safety_Authority (Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Safety_Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Safety_Kind) = Safety_Profile_Definition (Settings)
             and then F.Records.Get (Settings, "scalar.task.profile." & Safety_Kind) = Safety_Kind
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Safety_Kind))
               = Canonical_Set (Programme_Gates), "safety audit requires its independent profile and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Safety_Document
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Safety_Document & "|docs/phase12/component-proof.json|" & Safety_Index
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Safety_Kind,
             "safety audit file or verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "safety audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Safety_Kind) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Safety_Kind) = "1200",
             "safety audit isolation or execution limit changed");
      Check (Canonical_Set (F.Records.Get (Settings, "map.model." & Safety_Kind))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "safety audit model context policy changed");
   end Check_Safety_Authority;

   procedure Safety_Input (Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Safety_Kind);
      Fields.Include ("title", Audit_Title (Safety_Id));
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Safety_Document
                      & """},{""repository"":""quality_manager"",""path"":""" & Safety_Index
                      & """},{""repository"":""quality_manager"",""path"":""docs/phase12/component-proof.json""}]");
      Fields.Include ("verification", "[""independent sixteen-scenario safety and frozen producer verification""]");
      Fields.Include ("evidence", "Retain all sixteen safety outcomes, five qualified producer revisions, "
                      & "the historical model runtime and the native producer reference. No production credit.");
   end Safety_Input;

   function Is_Safety_Audit (Id : String) return Boolean is
      Existing, Settings : F.Records.Item;
   begin
      if Id /= Safety_Id or else not Task_Ids.Contains (Id) then return False; end if;
      F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
      Must ("read safety audit registration binding");
      if Task_Field (Existing, "kind") /= Safety_Kind then return False; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read safety audit registration authority");
      Check_Safety_Authority (Settings);
      return True;
   end Is_Safety_Audit;

   function Config_Profile_Definition (Owner_Only : Boolean := False) return String is
     ("receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
      & (if Owner_Only then "check-config-owner" else "check-config-audit") & " " & Config_Proof & " "
      & GNAT.SHA256.Digest (Read_Text (Config_Proof)));

   procedure Check_Config_Authority (Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Config_Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Config_Kind) = Config_Profile_Definition
             and then F.Records.Get (Settings, "profile.phase12_config_owner_frozen")
               = Config_Profile_Definition (Owner_Only => True)
             and then F.Records.Get (Settings, "scalar.task.profile." & Config_Kind) = Config_Kind
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Config_Kind))
               = Canonical_Set (Programme_Gates), "configuration audit requires its frozen owner and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Config_Document
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Config_Document & "|" & Config_Proof
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Config_Kind,
             "configuration audit file or independent verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "configuration audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Config_Kind) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Config_Kind) = "1200"
             and then Canonical_Set (F.Records.Get (Settings, "map.model." & Config_Kind))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "configuration audit isolation, execution cap or model policy changed");
   end Check_Config_Authority;

   procedure Config_Input (Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Config_Kind);
      Fields.Include ("title", Config_Id & ": Audit qualified production configuration");
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Config_Proof
                      & """},{""repository"":""quality_manager"",""path"":""" & Config_Document & """}]");
      Fields.Include ("verification", "[""independent exact owner qualification and captured configuration audit""]");
      Fields.Include ("evidence", "Record the qualified owner revision, measured complete coverage, evidence manifest "
                      & "and preceding native safety audit. Configuration validation provides "
                      & "no operational authority.");
   end Config_Input;

   function Is_Config_Audit (Id : String) return Boolean is
      Existing, Settings : F.Records.Item;
   begin
      if Id /= Config_Id or else not Task_Ids.Contains (Id) then return False; end if;
      F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
      Must ("read configuration audit registration binding");
      if Task_Field (Existing, "kind") /= Config_Kind then return False; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read configuration audit registration authority");
      Check_Config_Authority (Settings);
      return True;
   end Is_Config_Audit;

   procedure Check_Captured_Config_Work is
      Selected : Unbounded_String;
      Definition, Runtime, Settings, Invocation : F.Records.Item;
      Found : Natural := 0;
   begin
      for Id of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Id, Definition, Status);
         Must ("read captured configuration task identity");
         if Task_Field (Definition, "phase12_id") = Config_Id
           and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "configuration task identity is ambiguous");
            Check (Task_Field (Definition, "kind") = Config_Kind, "configuration audit has not been admitted");
            Selected := To_Unbounded_String (Id);
         end if;
      end loop;
      Check (Length (Selected) > 0, "configuration programme task is absent");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "verification" | "complete",
             "configuration completion requires successful captured native work");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read captured configuration authority");
      Check_Config_Authority (Settings);
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read captured configuration generation");
      Check (F.Records.Get (Runtime, "generation") /= "0"
             and then F.Records.Get (Runtime, "changed_files") = Config_Document
             and then Ada.Directories.Exists (Config_Document), "configuration audit was not captured by native work");
      for Name of F.Stores.Names (Native, F.Invocations_Area) loop
         F.Stores.Read (Native, F.Invocations_Area, Name, Invocation, Status);
         Must ("read captured model invocation binding");
         if F.Records.Get (Invocation, "schema_id") = "model.invocation"
           and then F.Records.Get (Invocation, "task") = To_String (Selected)
           and then F.Records.Get (Invocation, "generation") = F.Records.Get (Runtime, "generation")
         then
            Check (F.Records.Get (Invocation, "state") = "completed"
                   and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result")
                   and then F.Records.Get (Invocation, "agent") = F.Records.Get (Runtime, "active_agent")
                   and then F.Records.Get (Invocation, "result_contract") = "work_claim"
                   and then F.Records.Get (Invocation, "resolved.max_steps") = "24"
                   and then F.Records.Get (Invocation, "resolved.max_seconds") = "1200"
                   and then F.Records.Get (Invocation, "resolved.verification_profile") = Config_Kind,
                   "configuration completion requires the successful bounded model invocation");
            Found := Found + 1;
         end if;
      end loop;
      Check (Found = 1, "configuration completion requires one exact current-generation model invocation");
   end Check_Captured_Config_Work;

   function Deployment_Profile_Definition (Owner_Only : Boolean := False) return String is
     ("receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
      & (if Owner_Only then "check-deployment-owner" else "check-deployment-audit") & " " & Deployment_Proof & " "
      & GNAT.SHA256.Digest (Read_Text (Deployment_Proof)));

   procedure Check_Deployment_Authority (Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Deployment_Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Deployment_Kind) = Deployment_Profile_Definition
             and then F.Records.Get (Settings, "profile.phase12_deployment_owner_frozen")
               = Deployment_Profile_Definition (Owner_Only => True)
             and then F.Records.Get (Settings, "scalar.task.profile." & Deployment_Kind) = Deployment_Kind
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Deployment_Kind))
               = Canonical_Set (Programme_Gates), "deployment audit requires its frozen owner and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Deployment_Document
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Deployment_Document & "|" & Deployment_Proof
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Deployment_Kind,
             "deployment audit file or independent verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "deployment audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Deployment_Kind) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Deployment_Kind) = "1200"
             and then Canonical_Set (F.Records.Get (Settings, "map.model." & Deployment_Kind))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "deployment audit isolation, execution cap or model policy changed");
   end Check_Deployment_Authority;

   procedure Deployment_Input (Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Deployment_Kind);
      Fields.Include ("title", Deployment_Id & ": Audit qualified production deployment");
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Deployment_Proof
                      & """},{""repository"":""quality_manager"",""path"":""" & Deployment_Document & """}]");
      Fields.Include ("verification", "[""independent exact owner qualification and captured deployment audit""]");
      Fields.Include ("evidence", "Record the qualified owner revision, measured complete coverage, evidence manifest "
                      & "and preceding native B01 audit. Configuration validation provides "
                      & "no operational authority.");
   end Deployment_Input;

   function Is_Deployment_Audit (Id : String) return Boolean is
      Existing, Settings : F.Records.Item;
   begin
      if Id /= Deployment_Id or else not Task_Ids.Contains (Id) then return False; end if;
      F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
      Must ("read deployment audit registration binding");
      if Task_Field (Existing, "kind") /= Deployment_Kind then return False; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read deployment audit registration authority");
      Check_Deployment_Authority (Settings);
      return True;
   end Is_Deployment_Audit;

   procedure Check_Captured_Deployment_Work is
      Selected : Unbounded_String;
      Definition, Runtime, Settings, Invocation : F.Records.Item;
      Found : Natural := 0;
   begin
      for Id of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Id, Definition, Status);
         Must ("read captured deployment task identity");
         if Task_Field (Definition, "phase12_id") = Deployment_Id
           and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "deployment task identity is ambiguous");
            Check (Task_Field (Definition, "kind") = Deployment_Kind, "deployment audit has not been admitted");
            Selected := To_Unbounded_String (Id);
         end if;
      end loop;
      Check (Length (Selected) > 0, "deployment programme task is absent");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "verification" | "complete",
             "deployment completion requires successful captured native work");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read captured deployment authority");
      Check_Deployment_Authority (Settings);
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read captured deployment generation");
      Check (F.Records.Get (Runtime, "generation") /= "0"
             and then F.Records.Get (Runtime, "changed_files") = Deployment_Document
             and then Ada.Directories.Exists (Deployment_Document), "deployment audit was not captured by native work");
      for Name of F.Stores.Names (Native, F.Invocations_Area) loop
         F.Stores.Read (Native, F.Invocations_Area, Name, Invocation, Status);
         Must ("read captured model invocation binding");
         if F.Records.Get (Invocation, "schema_id") = "model.invocation"
           and then F.Records.Get (Invocation, "task") = To_String (Selected)
           and then F.Records.Get (Invocation, "generation") = F.Records.Get (Runtime, "generation")
         then
            Check (F.Records.Get (Invocation, "state") = "completed"
                   and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result")
                   and then F.Records.Get (Invocation, "agent") = F.Records.Get (Runtime, "active_agent")
                   and then F.Records.Get (Invocation, "result_contract") = "work_claim"
                   and then F.Records.Get (Invocation, "resolved.max_steps") = "24"
                   and then F.Records.Get (Invocation, "resolved.max_seconds") = "1200"
                   and then F.Records.Get (Invocation, "resolved.verification_profile") = Deployment_Kind,
                   "deployment completion requires the successful bounded model invocation");
            Found := Found + 1;
         end if;
      end loop;
      Check (Found = 1, "deployment completion requires one exact current-generation model invocation");
   end Check_Captured_Deployment_Work;

   function Installation_Profile_Definition (Owner_Only : Boolean := False) return String is
     ("receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
      & (if Owner_Only then "check-installation-owner" else "check-installation-audit") & " " & Installation_Proof & " "
      & GNAT.SHA256.Digest (Read_Text (Installation_Proof)));

   procedure Check_Installation_Authority (Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Installation_Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Installation_Kind) = Installation_Profile_Definition
             and then F.Records.Get (Settings, "profile.phase12_installation_owner_frozen")
               = Installation_Profile_Definition (Owner_Only => True)
             and then F.Records.Get (Settings, "scalar.task.profile." & Installation_Kind) = Installation_Kind
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Installation_Kind))
               = Canonical_Set (Programme_Gates), "installation audit requires its frozen owner and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Installation_Document
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Installation_Document & "|" & Installation_Proof
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Installation_Kind,
             "installation audit file or independent verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "installation audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Installation_Kind) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Installation_Kind) = "1200"
             and then Canonical_Set (F.Records.Get (Settings, "map.model." & Installation_Kind))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "installation audit isolation, execution cap or model policy changed");
   end Check_Installation_Authority;

   procedure Installation_Input (Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Installation_Kind);
      Fields.Include ("title", Installation_Id & ": Audit qualified production installation");
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Installation_Proof
                      & """},{""repository"":""quality_manager"",""path"":""" & Installation_Document & """}]");
      Fields.Include ("verification", "[""independent exact owner qualification and captured installation audit""]");
      Fields.Include ("evidence", "Record the qualified owner revision, measured complete coverage, evidence manifest "
                      & "and preceding native B02 audit. Configuration validation provides "
                      & "no operational authority.");
   end Installation_Input;

   function Is_Installation_Audit (Id : String) return Boolean is
      Existing, Settings : F.Records.Item;
   begin
      if Id /= Installation_Id or else not Task_Ids.Contains (Id) then return False; end if;
      F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
      Must ("read installation audit registration binding");
      if Task_Field (Existing, "kind") /= Installation_Kind then return False; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read installation audit registration authority");
      Check_Installation_Authority (Settings);
      return True;
   end Is_Installation_Audit;

   procedure Check_Captured_Installation_Work is
      Selected : Unbounded_String;
      Definition, Runtime, Settings, Invocation : F.Records.Item;
      Found : Natural := 0;
   begin
      for Id of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Id, Definition, Status);
         Must ("read captured installation task identity");
         if Task_Field (Definition, "phase12_id") = Installation_Id
           and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "installation task identity is ambiguous");
            Check (Task_Field (Definition, "kind") = Installation_Kind, "installation audit has not been admitted");
            Selected := To_Unbounded_String (Id);
         end if;
      end loop;
      Check (Length (Selected) > 0, "installation programme task is absent");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "verification" | "complete",
             "installation completion requires successful captured native work");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read captured installation authority");
      Check_Installation_Authority (Settings);
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read captured installation generation");
      Check (F.Records.Get (Runtime, "generation") /= "0"
             and then F.Records.Get (Runtime, "changed_files") = Installation_Document
             and then Ada.Directories.Exists (Installation_Document),
             "installation audit was not captured by native work");
      for Name of F.Stores.Names (Native, F.Invocations_Area) loop
         F.Stores.Read (Native, F.Invocations_Area, Name, Invocation, Status);
         Must ("read captured model invocation binding");
         if F.Records.Get (Invocation, "schema_id") = "model.invocation"
           and then F.Records.Get (Invocation, "task") = To_String (Selected)
           and then F.Records.Get (Invocation, "generation") = F.Records.Get (Runtime, "generation")
         then
            Check (F.Records.Get (Invocation, "state") = "completed"
                   and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result")
                   and then F.Records.Get (Invocation, "agent") = F.Records.Get (Runtime, "active_agent")
                   and then F.Records.Get (Invocation, "result_contract") = "work_claim"
                   and then F.Records.Get (Invocation, "resolved.max_steps") = "24"
                   and then F.Records.Get (Invocation, "resolved.max_seconds") = "1200"
                   and then F.Records.Get (Invocation, "resolved.verification_profile") = Installation_Kind,
                   "installation completion requires the successful bounded model invocation");
            Found := Found + 1;
         end if;
      end loop;
      Check (Found = 1, "installation completion requires one exact current-generation model invocation");
   end Check_Captured_Installation_Work;

   function Service_Profile_Definition (Owner_Only : Boolean := False) return String is
     ("receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
      & (if Owner_Only then "check-service-owner" else "check-service-audit") & " " & Service_Proof & " "
      & GNAT.SHA256.Digest (Read_Text (Service_Proof)));

   procedure Check_Service_Authority (Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Service_Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Service_Kind) = Service_Profile_Definition
             and then F.Records.Get (Settings, "profile.phase12_service_owner_frozen")
               = Service_Profile_Definition (Owner_Only => True)
             and then F.Records.Get (Settings, "scalar.task.profile." & Service_Kind) = Service_Kind
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Service_Kind))
               = Canonical_Set (Programme_Gates), "service audit requires its frozen owner and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Service_Document
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Service_Document & "|" & Service_Proof
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Service_Kind,
             "service audit file or independent verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "service audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Service_Kind) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Service_Kind) = "1200"
             and then Canonical_Set (F.Records.Get (Settings, "map.model." & Service_Kind))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "service audit isolation, execution cap or model policy changed");
   end Check_Service_Authority;

   procedure Service_Input (Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Service_Kind);
      Fields.Include ("title", Service_Id & ": Audit qualified production service");
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Service_Proof
                      & """},{""repository"":""quality_manager"",""path"":""" & Service_Document & """}]");
      Fields.Include ("verification", "[""independent exact owner qualification and captured service audit""]");
      Fields.Include ("evidence", "Record the qualified owner revision, measured complete coverage, evidence manifest "
                      & "and preceding native B03 audit. Configuration validation provides "
                      & "no operational authority.");
   end Service_Input;

   function Is_Service_Audit (Id : String) return Boolean is
      Existing, Settings : F.Records.Item;
   begin
      if Id /= Service_Id or else not Task_Ids.Contains (Id) then return False; end if;
      F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
      Must ("read service audit registration binding");
      if Task_Field (Existing, "kind") /= Service_Kind then return False; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read service audit registration authority");
      Check_Service_Authority (Settings);
      return True;
   end Is_Service_Audit;

   procedure Check_Captured_Service_Work is
      Selected : Unbounded_String;
      Definition, Runtime, Settings, Invocation : F.Records.Item;
      Found : Natural := 0;
   begin
      for Id of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Id, Definition, Status);
         Must ("read captured service task identity");
         if Task_Field (Definition, "phase12_id") = Service_Id
           and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "service task identity is ambiguous");
            Check (Task_Field (Definition, "kind") = Service_Kind, "service audit has not been admitted");
            Selected := To_Unbounded_String (Id);
         end if;
      end loop;
      Check (Length (Selected) > 0, "service programme task is absent");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "verification" | "complete",
             "service completion requires successful captured native work");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read captured service authority");
      Check_Service_Authority (Settings);
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read captured service generation");
      Check (F.Records.Get (Runtime, "generation") /= "0"
             and then F.Records.Get (Runtime, "changed_files") = Service_Document
             and then Ada.Directories.Exists (Service_Document),
             "service audit was not captured by native work");
      for Name of F.Stores.Names (Native, F.Invocations_Area) loop
         F.Stores.Read (Native, F.Invocations_Area, Name, Invocation, Status);
         Must ("read captured model invocation binding");
         if F.Records.Get (Invocation, "schema_id") = "model.invocation"
           and then F.Records.Get (Invocation, "task") = To_String (Selected)
           and then F.Records.Get (Invocation, "generation") = F.Records.Get (Runtime, "generation")
         then
            Check (F.Records.Get (Invocation, "state") = "completed"
                   and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result")
                   and then F.Records.Get (Invocation, "agent") = F.Records.Get (Runtime, "active_agent")
                   and then F.Records.Get (Invocation, "result_contract") = "work_claim"
                   and then F.Records.Get (Invocation, "resolved.max_steps") = "24"
                   and then F.Records.Get (Invocation, "resolved.max_seconds") = "1200"
                   and then F.Records.Get (Invocation, "resolved.verification_profile") = Service_Kind,
                   "service completion requires the successful bounded model invocation");
            Found := Found + 1;
         end if;
      end loop;
      Check (Found = 1, "service completion requires one exact current-generation model invocation");
   end Check_Captured_Service_Work;

   function Discovery_Profile_Definition (Owner_Only : Boolean := False) return String is
     ("receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
      & (if Owner_Only then "check-discovery-owner" else "check-discovery-audit") & " " & Discovery_Proof & " "
      & GNAT.SHA256.Digest (Read_Text (Discovery_Proof)));

   procedure Check_Discovery_Authority (Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Discovery_Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Discovery_Kind) = Discovery_Profile_Definition
             and then F.Records.Get (Settings, "profile.phase12_discovery_owner_frozen")
               = Discovery_Profile_Definition (Owner_Only => True)
             and then F.Records.Get (Settings, "scalar.task.profile." & Discovery_Kind) = Discovery_Kind
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Discovery_Kind))
               = Canonical_Set (Programme_Gates), "discovery audit requires its frozen owner and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Discovery_Document
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Discovery_Document & "|" & Discovery_Proof
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Discovery_Kind,
             "discovery audit file or independent verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "discovery audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Discovery_Kind) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Discovery_Kind) = "1200"
             and then Canonical_Set (F.Records.Get (Settings, "map.model." & Discovery_Kind))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "discovery audit isolation, execution cap or model policy changed");
   end Check_Discovery_Authority;

   procedure Discovery_Input (Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Discovery_Kind);
      Fields.Include ("title", Discovery_Id & ": Audit qualified production discovery");
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Discovery_Proof
                      & """},{""repository"":""quality_manager"",""path"":""" & Discovery_Document & """}]");
      Fields.Include ("verification", "[""independent exact owner qualification and captured discovery audit""]");
      Fields.Include ("evidence", "Record the qualified owner revision, measured complete coverage, evidence manifest "
                      & "and preceding native B01 audit. Configuration validation provides "
                      & "no operational authority.");
   end Discovery_Input;

   function Is_Discovery_Audit (Id : String) return Boolean is
      Existing, Settings : F.Records.Item;
   begin
      if Id /= Discovery_Id or else not Task_Ids.Contains (Id) then return False; end if;
      F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
      Must ("read discovery audit registration binding");
      if Task_Field (Existing, "kind") /= Discovery_Kind then return False; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read discovery audit registration authority");
      Check_Discovery_Authority (Settings);
      return True;
   end Is_Discovery_Audit;

   procedure Check_Captured_Discovery_Work is
      Selected : Unbounded_String;
      Definition, Runtime, Settings, Invocation : F.Records.Item;
      Found : Natural := 0;
   begin
      for Id of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Id, Definition, Status);
         Must ("read captured discovery task identity");
         if Task_Field (Definition, "phase12_id") = Discovery_Id
           and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "discovery task identity is ambiguous");
            Check (Task_Field (Definition, "kind") = Discovery_Kind, "discovery audit has not been admitted");
            Selected := To_Unbounded_String (Id);
         end if;
      end loop;
      Check (Length (Selected) > 0, "discovery programme task is absent");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "verification" | "complete",
             "discovery completion requires successful captured native work");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read captured discovery authority");
      Check_Discovery_Authority (Settings);
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read captured discovery generation");
      Check (F.Records.Get (Runtime, "generation") /= "0"
             and then F.Records.Get (Runtime, "changed_files") = Discovery_Document
             and then Ada.Directories.Exists (Discovery_Document),
             "discovery audit was not captured by native work");
      for Name of F.Stores.Names (Native, F.Invocations_Area) loop
         F.Stores.Read (Native, F.Invocations_Area, Name, Invocation, Status);
         Must ("read captured model invocation binding");
         if F.Records.Get (Invocation, "schema_id") = "model.invocation"
           and then F.Records.Get (Invocation, "task") = To_String (Selected)
           and then F.Records.Get (Invocation, "generation") = F.Records.Get (Runtime, "generation")
         then
            Check (F.Records.Get (Invocation, "state") = "completed"
                   and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result")
                   and then F.Records.Get (Invocation, "agent") = F.Records.Get (Runtime, "active_agent")
                   and then F.Records.Get (Invocation, "result_contract") = "work_claim"
                   and then F.Records.Get (Invocation, "resolved.max_steps") = "24"
                   and then F.Records.Get (Invocation, "resolved.max_seconds") = "1200"
                   and then F.Records.Get (Invocation, "resolved.verification_profile") = Discovery_Kind,
                   "discovery completion requires the successful bounded model invocation");
            Found := Found + 1;
         end if;
      end loop;
      Check (Found = 1, "discovery completion requires one exact current-generation model invocation");
   end Check_Captured_Discovery_Work;

   function Initialization_Profile_Definition (Owner_Only : Boolean := False) return String is
     ("receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
      & (if Owner_Only then "check-initialization-owner" else "check-initialization-audit") & " "
      & Initialization_Proof & " "
      & GNAT.SHA256.Digest (Read_Text (Initialization_Proof)));

   procedure Check_Initialization_Authority (Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Initialization_Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Initialization_Kind) = Initialization_Profile_Definition
             and then F.Records.Get (Settings, "profile.phase12_initialization_owner_frozen")
               = Initialization_Profile_Definition (Owner_Only => True)
             and then F.Records.Get (Settings, "scalar.task.profile." & Initialization_Kind) = Initialization_Kind
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Initialization_Kind))
               = Canonical_Set (Programme_Gates), "initialization audit requires its frozen owner and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Initialization_Document
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Initialization_Document & "|" & Initialization_Proof
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Initialization_Kind,
             "initialization audit file or independent verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "initialization audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Initialization_Kind) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Initialization_Kind) = "1200"
             and then Canonical_Set (F.Records.Get (Settings, "map.model." & Initialization_Kind))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "initialization audit isolation, execution cap or model policy changed");
   end Check_Initialization_Authority;

   procedure Initialization_Input (Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Initialization_Kind);
      Fields.Include ("title", Initialization_Id & ": Audit qualified production initialization");
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Initialization_Proof
                      & """},{""repository"":""quality_manager"",""path"":""" & Initialization_Document & """}]");
      Fields.Include ("verification", "[""independent exact owner qualification and captured initialization audit""]");
      Fields.Include ("evidence", "Record the qualified owner revision, measured complete coverage, evidence manifest "
                      & "and preceding native B01 audit. Configuration validation provides "
                      & "no operational authority.");
   end Initialization_Input;

   function Is_Initialization_Audit (Id : String) return Boolean is
      Existing, Settings : F.Records.Item;
   begin
      if Id /= Initialization_Id or else not Task_Ids.Contains (Id) then return False; end if;
      F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
      Must ("read initialization audit registration binding");
      if Task_Field (Existing, "kind") /= Initialization_Kind then return False; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read initialization audit registration authority");
      Check_Initialization_Authority (Settings);
      return True;
   end Is_Initialization_Audit;

   procedure Check_Captured_Initialization_Work is
      Selected : Unbounded_String;
      Definition, Runtime, Settings, Invocation : F.Records.Item;
      Found : Natural := 0;
   begin
      for Id of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Id, Definition, Status);
         Must ("read captured initialization task identity");
         if Task_Field (Definition, "phase12_id") = Initialization_Id
           and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "initialization task identity is ambiguous");
            Check (Task_Field (Definition, "kind") = Initialization_Kind, "initialization audit has not been admitted");
            Selected := To_Unbounded_String (Id);
         end if;
      end loop;
      Check (Length (Selected) > 0, "initialization programme task is absent");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "verification" | "complete",
             "initialization completion requires successful captured native work");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read captured initialization authority");
      Check_Initialization_Authority (Settings);
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read captured initialization generation");
      Check (F.Records.Get (Runtime, "generation") /= "0"
             and then F.Records.Get (Runtime, "changed_files") = Initialization_Document
             and then Ada.Directories.Exists (Initialization_Document),
             "initialization audit was not captured by native work");
      for Name of F.Stores.Names (Native, F.Invocations_Area) loop
         F.Stores.Read (Native, F.Invocations_Area, Name, Invocation, Status);
         Must ("read captured model invocation binding");
         if F.Records.Get (Invocation, "schema_id") = "model.invocation"
           and then F.Records.Get (Invocation, "task") = To_String (Selected)
           and then F.Records.Get (Invocation, "generation") = F.Records.Get (Runtime, "generation")
         then
            Check (F.Records.Get (Invocation, "state") = "completed"
                   and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result")
                   and then F.Records.Get (Invocation, "agent") = F.Records.Get (Runtime, "active_agent")
                   and then F.Records.Get (Invocation, "result_contract") = "work_claim"
                   and then F.Records.Get (Invocation, "resolved.max_steps") = "24"
                   and then F.Records.Get (Invocation, "resolved.max_seconds") = "1200"
                   and then F.Records.Get (Invocation, "resolved.verification_profile") = Initialization_Kind,
                   "initialization completion requires the successful bounded model invocation");
            Found := Found + 1;
         end if;
      end loop;
      Check (Found = 1, "initialization completion requires one exact current-generation model invocation");
   end Check_Captured_Initialization_Work;

   function Onboarding_Profile_Definition (Owner_Only : Boolean := False) return String is
     ("receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
      & (if Owner_Only then "check-onboarding-owner" else "check-onboarding-audit") & " "
      & Onboarding_Proof & " "
      & GNAT.SHA256.Digest (Read_Text (Onboarding_Proof)));

   procedure Check_Onboarding_Authority (Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Onboarding_Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Onboarding_Kind) = Onboarding_Profile_Definition
             and then F.Records.Get (Settings, "profile.phase12_onboarding_owner_frozen")
               = Onboarding_Profile_Definition (Owner_Only => True)
             and then F.Records.Get (Settings, "scalar.task.profile." & Onboarding_Kind) = Onboarding_Kind
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Onboarding_Kind))
               = Canonical_Set (Programme_Gates), "onboarding audit requires its frozen owner and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Onboarding_Document
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Onboarding_Document & "|" & Onboarding_Proof
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Onboarding_Kind,
             "onboarding audit file or independent verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "onboarding audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Onboarding_Kind) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Onboarding_Kind) = "1200"
             and then Canonical_Set (F.Records.Get (Settings, "map.model." & Onboarding_Kind))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "onboarding audit isolation, execution cap or model policy changed");
   end Check_Onboarding_Authority;

   procedure Onboarding_Input (Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Onboarding_Kind);
      Fields.Include ("title", Onboarding_Id & ": Audit qualified project onboarding");
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Onboarding_Proof
                      & """},{""repository"":""quality_manager"",""path"":""" & Onboarding_Document & """}]");
      Fields.Include ("verification", "[""independent exact owner qualification and captured onboarding audit""]");
      Fields.Include ("evidence", "Record the qualified owner revision, measured complete coverage, evidence manifest "
                      & "and preceding native B06 audit. Configuration validation provides "
                      & "no operational authority.");
   end Onboarding_Input;

   function Is_Onboarding_Audit (Id : String) return Boolean is
      Existing, Settings : F.Records.Item;
   begin
      if Id /= Onboarding_Id or else not Task_Ids.Contains (Id) then return False; end if;
      F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
      Must ("read onboarding audit registration binding");
      if Task_Field (Existing, "kind") /= Onboarding_Kind then return False; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read onboarding audit registration authority");
      Check_Onboarding_Authority (Settings);
      return True;
   end Is_Onboarding_Audit;

   procedure Check_Captured_Onboarding_Work is
      Selected : Unbounded_String;
      Definition, Runtime, Settings, Invocation : F.Records.Item;
      Found : Natural := 0;
   begin
      for Id of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Id, Definition, Status);
         Must ("read captured onboarding task identity");
         if Task_Field (Definition, "phase12_id") = Onboarding_Id
           and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "onboarding task identity is ambiguous");
            Check (Task_Field (Definition, "kind") = Onboarding_Kind, "onboarding audit has not been admitted");
            Selected := To_Unbounded_String (Id);
         end if;
      end loop;
      Check (Length (Selected) > 0, "onboarding programme task is absent");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "verification" | "complete",
             "onboarding completion requires successful captured native work");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read captured onboarding authority");
      Check_Onboarding_Authority (Settings);
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read captured onboarding generation");
      Check (F.Records.Get (Runtime, "generation") /= "0"
             and then F.Records.Get (Runtime, "changed_files") = Onboarding_Document
             and then Ada.Directories.Exists (Onboarding_Document),
             "onboarding audit was not captured by native work");
      for Name of F.Stores.Names (Native, F.Invocations_Area) loop
         F.Stores.Read (Native, F.Invocations_Area, Name, Invocation, Status);
         Must ("read captured model invocation binding");
         if F.Records.Get (Invocation, "schema_id") = "model.invocation"
           and then F.Records.Get (Invocation, "task") = To_String (Selected)
           and then F.Records.Get (Invocation, "generation") = F.Records.Get (Runtime, "generation")
         then
            Check (F.Records.Get (Invocation, "state") = "completed"
                   and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result")
                   and then F.Records.Get (Invocation, "agent") = F.Records.Get (Runtime, "active_agent")
                   and then F.Records.Get (Invocation, "result_contract") = "work_claim"
                   and then F.Records.Get (Invocation, "resolved.max_steps") = "24"
                   and then F.Records.Get (Invocation, "resolved.max_seconds") = "1200"
                   and then F.Records.Get (Invocation, "resolved.verification_profile") = Onboarding_Kind,
                   "onboarding completion requires the successful bounded model invocation");
            Found := Found + 1;
         end if;
      end loop;
      Check (Found = 1, "onboarding completion requires one exact current-generation model invocation");
   end Check_Captured_Onboarding_Work;

   function Snapshot_Profile_Definition (Owner_Only : Boolean := False) return String is
     ("receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
      & (if Owner_Only then "check-snapshot-owner" else "check-snapshot-audit") & " "
      & Snapshot_Proof & " "
      & GNAT.SHA256.Digest (Read_Text (Snapshot_Proof)));

   procedure Check_Snapshot_Authority (Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Snapshot_Kind & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Snapshot_Kind) = Snapshot_Profile_Definition
             and then F.Records.Get (Settings, "profile.phase12_snapshot_owner_frozen")
               = Snapshot_Profile_Definition (Owner_Only => True)
             and then F.Records.Get (Settings, "scalar.task.profile." & Snapshot_Kind) = Snapshot_Kind
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Snapshot_Kind))
               = Canonical_Set (Programme_Gates), "snapshot audit requires its frozen owner and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Snapshot_Document
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Snapshot_Document & "|" & Snapshot_Proof
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Snapshot_Kind,
             "snapshot audit file or independent verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "snapshot audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Snapshot_Kind) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Snapshot_Kind) = "1200"
             and then Canonical_Set (F.Records.Get (Settings, "map.model." & Snapshot_Kind))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "snapshot audit isolation, execution cap or model policy changed");
   end Check_Snapshot_Authority;

   procedure Snapshot_Input (Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Snapshot_Kind);
      Fields.Include ("title", Snapshot_Id & ": Audit qualified state snapshots");
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Snapshot_Proof
                      & """},{""repository"":""quality_manager"",""path"":""" & Snapshot_Document & """}]");
      Fields.Include ("verification", "[""independent exact owner qualification and captured snapshot audit""]");
      Fields.Include ("evidence", "Record the qualified owner revision, measured complete coverage, evidence manifest "
                      & "and preceding native A16 audit. Snapshot qualification provides "
                      & "no operational authority.");
   end Snapshot_Input;

   function Is_Snapshot_Audit (Id : String) return Boolean is
      Existing, Settings : F.Records.Item;
   begin
      if Id /= Snapshot_Id or else not Task_Ids.Contains (Id) then return False; end if;
      F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
      Must ("read snapshot audit registration binding");
      if Task_Field (Existing, "kind") /= Snapshot_Kind then return False; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read snapshot audit registration authority");
      Check_Snapshot_Authority (Settings);
      return True;
   end Is_Snapshot_Audit;

   procedure Check_Captured_Snapshot_Work is
      Selected : Unbounded_String;
      Definition, Runtime, Settings, Invocation : F.Records.Item;
      Found : Natural := 0;
   begin
      for Id of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Id, Definition, Status);
         Must ("read captured snapshot task identity");
         if Task_Field (Definition, "phase12_id") = Snapshot_Id
           and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "snapshot task identity is ambiguous");
            Check (Task_Field (Definition, "kind") = Snapshot_Kind, "snapshot audit has not been admitted");
            Selected := To_Unbounded_String (Id);
         end if;
      end loop;
      Check (To_String (Selected) = "TASK-027", "wrong native snapshot task");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "verification" | "complete",
             "snapshot completion requires successful captured native work");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read captured snapshot authority");
      Check_Snapshot_Authority (Settings);
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read captured snapshot generation");
      Check (F.Records.Get (Runtime, "generation") /= "0"
             and then F.Records.Get (Runtime, "changed_files") = Snapshot_Document
             and then Ada.Directories.Exists (Snapshot_Document),
             "snapshot audit was not captured by native work");
      for Name of F.Stores.Names (Native, F.Invocations_Area) loop
         F.Stores.Read (Native, F.Invocations_Area, Name, Invocation, Status);
         Must ("read captured model invocation binding");
         if F.Records.Get (Invocation, "schema_id") = "model.invocation"
           and then F.Records.Get (Invocation, "task") = To_String (Selected)
           and then F.Records.Get (Invocation, "generation") = F.Records.Get (Runtime, "generation")
         then
            Check (F.Records.Get (Invocation, "state") = "completed"
                   and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result")
                   and then F.Records.Get (Invocation, "agent") = F.Records.Get (Runtime, "active_agent")
                   and then F.Records.Get (Invocation, "result_contract") = "work_claim"
                   and then F.Records.Get (Invocation, "resolved.max_steps") = "24"
                   and then F.Records.Get (Invocation, "resolved.max_seconds") = "1200"
                   and then F.Records.Get (Invocation, "resolved.verification_profile") = Snapshot_Kind,
                   "snapshot completion requires the successful bounded model invocation");
            Found := Found + 1;
         end if;
      end loop;
      Check (Found = 1, "snapshot completion requires one exact current-generation model invocation");
   end Check_Captured_Snapshot_Work;

   type Review is (Backup_Review, Dependency_Review, Publication_Review, Graph_Review,
                   Schedule_Review, Algorithms_Review, Restore_Review, Invalidation_Review,
                   Drill_Review, Overlay_Review, Downstream_Review, Scheduling_Review, Reports_Review,
                   Orchestration_Review, Notification_Review, Inbox_Review, Delivery_Review, Local_Review,
                   Transport_Review, Summary_Review, Controls_Review, Capability_Review, Estimate_Review,
                   Reservation_Review,
                   Admission_Review,
                   Deferral_Review,
                   Explanation_Review,
                   Health_Review,
                   Supervisor_Review,
                   Gating_Review,
                   Supervision_Review,
                   Contract_Review,
                   Workflow_Review,
                   Stages_Review,
                   Metrics_Review,
                   Signatures_Review);
   package Inventory_Audits is
      function Label (K : Review) return String is
        (case K is
            when Backup_Review => "backup", when Dependency_Review => "dependency",
            when Publication_Review => "publication", when Graph_Review => "graph",
            when Schedule_Review => "schedule", when Algorithms_Review => "algorithms",
            when Restore_Review => "restore", when Invalidation_Review => "invalidation",
            when Drill_Review => "drill", when Overlay_Review => "overlay",
            when Downstream_Review => "downstream", when Scheduling_Review => "scheduling",
            when Reports_Review => "reports", when Orchestration_Review => "orchestration",
            when Notification_Review => "notification",
            when Inbox_Review => "inbox",
            when Delivery_Review => "delivery",
            when Local_Review => "local",
            when Transport_Review => "transport",
            when Summary_Review => "summary",
            when Controls_Review => "controls",
            when Capability_Review => "capability",
            when Estimate_Review => "estimate",
            when Reservation_Review => "reservation",
            when Admission_Review => "admission",
            when Deferral_Review => "deferral",
            when Explanation_Review => "explanation",
            when Health_Review => "health",
            when Supervisor_Review => "supervisor",
            when Gating_Review => "gating",
            when Supervision_Review => "supervision",
            when Contract_Review => "contract",
            when Workflow_Review => "workflow",
            when Stages_Review => "stages",
            when Metrics_Review => "metrics",
            when Signatures_Review => "signatures");
      function Id (K : Review) return String is
        (case K is
            when Backup_Review => "TASK-12B-09", when Dependency_Review => "TASK-12C-01",
            when Publication_Review => "TASK-12B-10", when Graph_Review => "TASK-12C-02",
            when Schedule_Review => "TASK-12B-11", when Algorithms_Review => "TASK-12C-03",
            when Restore_Review => "TASK-12B-12", when Invalidation_Review => "TASK-12C-04",
            when Drill_Review => "TASK-12B-13", when Overlay_Review => "TASK-12C-05",
            when Downstream_Review => "TASK-12C-06", when Scheduling_Review => "TASK-12C-07",
            when Reports_Review => "TASK-12C-08", when Orchestration_Review => "TASK-12C-09",
            when Notification_Review => "TASK-12D-01",
            when Inbox_Review => "TASK-12D-02",
            when Delivery_Review => "TASK-12D-03",
            when Local_Review => "TASK-12D-04",
            when Transport_Review => "TASK-12D-05",
            when Summary_Review => "TASK-12D-06",
            when Controls_Review => "TASK-12D-07",
            when Capability_Review => "TASK-12D-08",
            when Estimate_Review => "TASK-12D-09",
            when Reservation_Review => "TASK-12D-10",
            when Admission_Review => "TASK-12D-11",
            when Deferral_Review => "TASK-12D-12",
            when Explanation_Review => "TASK-12D-13",
            when Health_Review => "TASK-12D-14",
            when Supervisor_Review => "TASK-12D-15",
            when Gating_Review => "TASK-12D-16",
            when Supervision_Review => "TASK-12D-17",
            when Contract_Review => "TASK-12E-01",
            when Workflow_Review => "TASK-12E-02",
            when Stages_Review => "TASK-12E-03",
            when Metrics_Review => "TASK-12E-04",
            when Signatures_Review => "TASK-12E-05");
      function Kind (K : Review) return String is ("phase12_" & Label (K) & "_inventory");
      function Audit (K : Review) return String is ("docs/phase12/" & Label (K) & "-inventory-audit.md");
      procedure Register_Fields (K : Review; Fields : in out F.Tasks.Field_Map);
      procedure Prepare (K : Review);
      procedure Captured (K : Review);
      procedure Evidence (K : Review; Proof, Expected : String; With_Audit : Boolean);
   end Inventory_Audits;


   procedure Register is
      Change : F.Stores.Transaction;
      New_Id : Unbounded_String;
   begin
      for Native_Id of F.Tasks.List (Native) loop
         declare
            Value : F.Records.Item;
         begin
            F.Tasks.Definition (Native, Native_Id, Value, Status);
            Must ("index native task");
            declare
               Id : constant String := Task_Field (Value, "phase12_id");
            begin
               if Id /= "" then
                  if Task_Ids.Contains (Id) then
                     Check (F.Tasks.State_Of (Native, Native_Id) in "rejected" | "cancelled",
                            "duplicate native task binding: " & Id);
                  else
                     Task_Ids.Insert (Id, Native_Id);
                  end if;
               end if;
            end;
         end;
      end loop;
      for Index in 1 .. Document.Length (Requirement_Nodes) loop
         declare
            Node : constant D.Node := Document.Element (Requirement_Nodes, Index);
            Id : constant String := Field (Node, "id");
            Found : Boolean := False;
         begin
            for Native_Id of F.Intent.List (Native, F.Intent.Requirement) loop
               declare
                  Value : F.Intent.Entity;
               begin
                  F.Intent.Read (Native, F.Intent.Requirement, Native_Id, Value, Status);
                  Must ("read native requirement");
                  if To_String (Value.Provenance) = "phase12:" & Id then
                     Check (not Found, "duplicate native requirement binding: " & Id);
                     Check (To_String (Value.Text) = Field (Node, "text")
                            and then To_String (Value.Criteria) = Field (Node, "criteria"),
                            "requirement conflict: " & Id);
                     Requirement_Ids.Include (Id, Native_Id);
                     Found := True;
                  end if;
               end;
            end loop;
            if not Found then
               Change := F.Stores.No_Changes;
               F.Intent.Propose
                 (Native, Change, F.Intent.Requirement, "P12", Id, Field (Node, "text"), Field (Node, "criteria"),
                  "docs/phase12/requirements.md", "phase12:" & Id, "project", New_Id, Status);
               Must ("propose requirement");
               F.Stores.Commit (Native, Change, Status);
               Must ("commit requirement");
               Requirement_Ids.Include (Id, To_String (New_Id));
            end if;
            if Field (Node, "approval") in "implementation_plan" | "operator_approved"
              and then F.Intent.State_Of (Native, F.Intent.Requirement, Requirement_Ids (Id)) = "candidate"
            then
               Change := F.Stores.No_Changes;
               F.Intent.Move (Native, Change, F.Intent.Requirement, Requirement_Ids (Id), "accepted",
                              F.Transitions.Ordinary_Only, Status,
                              Actor => (if Field (Node, "approval") = "operator_approved"
                                        then "operator:phase12-thresholds" else "operator:phase12-plan"));
               Must ("accept operator requirement");
               F.Stores.Commit (Native, Change, Status);
               Must ("commit requirement acceptance");
            end if;
         end;
      end loop;
      for Index in 1 .. Document.Length (Task_Nodes) loop
         declare
            Node : constant D.Node := Document.Element (Task_Nodes, Index);
            Id : constant String := Field (Node, "id");
            Fields : F.Tasks.Field_Map;
            Requirements : constant D.Node := Document.Member (Node, "requirements");
            Linked : Unbounded_String;
            Audit_V2 : Boolean := False;
         begin
            for Number in 1 .. Document.Length (Requirements) loop
               if Number > 1 then Append (Linked, ASCII.LF); end if;
               Append (Linked, Requirement_Ids (Document.As_String (Document.Element (Requirements, Number))));
            end loop;
            Fields.Include ("title", Id & ": " & Field (Node, "goal"));
            Fields.Include ("kind", (if Id in "TASK-1200-01" | "TASK-1200-02"
                                    then "phase12_catalog" else "phase12_program"));
            if Id = "TASK-1200-03" and then Task_Ids.Contains (Id) then
               declare
                  Existing, Settings : F.Records.Item;
               begin
                  F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
                  Must ("read baseline task kind");
                  if F.Records.Get (Existing, "kind") = Baseline_Kind then
                     F.Configurations.Read (Native, Settings, Status);
                     Must ("read baseline audit gates");
                     Check (Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Baseline_Kind))
                            = Canonical_Set (Programme_Gates), "baseline audit must retain all seven gates");
                     Fields.Include ("kind", Baseline_Kind);
                  end if;
               end;
            end if;
            if Is_Component_Id (Id) and then Task_Ids.Contains (Id) then
               declare
                  Existing, Settings : F.Records.Item;
                  Kind : constant String := Component_Kind (Id);
               begin
                  F.Tasks.Definition (Native, Task_Ids (Id), Existing, Status);
                  Must ("read component audit definition");
                  if F.Records.Get (Existing, "kind") = Kind then
                     F.Configurations.Read (Native, Settings, Status);
                     Must ("read component audit gates");
                     Check_Component_Authority (Settings, Id);
                     Fields.Include ("kind", Kind);
                     Audit_V2 := Task_Field (Existing, "title") = Audit_Title (Id);
                  end if;
               end;
            end if;
            Fields.Include ("component", "phase12");
            Fields.Include ("phase12_id", Id);
            Fields.Include ("repository", Encoded (Node, "repositories"));
            Fields.Include ("requirements", To_String (Linked));
            Fields.Include ("entry_files", Encoded (Node, "entry_files"));
            Fields.Include ("permitted_modifications", Encoded (Node, "permissions"));
            Fields.Include ("acceptance", Encoded (Node, "acceptance"));
            Fields.Include ("verification", Encoded (Node, "verification"));
            Fields.Include
              ("evidence", "Native execution/verification IDs and committed owner revisions are required.");
            if Audit_V2 then
               Audit_Input (Fields, Id);
            end if;
            if Is_Safety_Audit (Id) then Safety_Input (Fields); end if;
            if Is_Config_Audit (Id) then Config_Input (Fields); end if;
            if Is_Deployment_Audit (Id) then Deployment_Input (Fields); end if;
            if Is_Installation_Audit (Id) then Installation_Input (Fields); end if;
            if Is_Service_Audit (Id) then Service_Input (Fields); end if;
            if Is_Discovery_Audit (Id) then Discovery_Input (Fields); end if;
            if Is_Initialization_Audit (Id) then Initialization_Input (Fields); end if;
         if Is_Onboarding_Audit (Id) then Onboarding_Input (Fields); end if;
         if Is_Snapshot_Audit (Id) then Snapshot_Input (Fields); end if;
         for K in Review loop
            if Id = Inventory_Audits.Id (K) then Inventory_Audits.Register_Fields (K, Fields); end if;
         end loop;
            if Task_Ids.Contains (Id) then
               declare
                  Value : F.Records.Item;
                  Native_Id : constant String := Task_Ids (Id);
               begin
                  F.Tasks.Definition (Native, Native_Id, Value, Status);
                  Must ("read native task");
                     for Cursor in Fields.Iterate loop
                        if F.Configurations.Value_Maps.Key (Cursor) /= "requirements" then
                           Check (Task_Field (Value, F.Configurations.Value_Maps.Key (Cursor)) =
                                  F.Configurations.Value_Maps.Element (Cursor), "task conflict: " & Id);
                        end if;
                     end loop;
                     for Cursor in Fields.Iterate loop
                        declare
                           Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
                           Expected : constant String := F.Configurations.Value_Maps.Element (Cursor);
                           Existing : constant String := Task_Field (Value, Name);
                        begin
                           if Name = "requirements" and then Existing /= Expected then
                              for Requirement of Requirement_Ids loop
                                 Check
                                   (Ada.Strings.Fixed.Index (ASCII.LF & Existing & ASCII.LF,
                                                            ASCII.LF & Requirement & ASCII.LF) = 0
                                    or else Ada.Strings.Fixed.Index (ASCII.LF & Expected & ASCII.LF,
                                                                    ASCII.LF & Requirement & ASCII.LF) /= 0,
                                    "requirement removal conflicts with native task: " & Id);
                              end loop;
                              declare
                                 Added : F.Tasks.Field_Map;
                              begin
                                 Added.Include ("requirements", Expected);
                                 Change := F.Stores.No_Changes;
                                 F.Tasks.Revise (Native, Change, Native_Id, Added, Status);
                                 Must ("extend task requirement links");
                                 F.Stores.Commit (Native, Change, Status);
                                 Must ("commit requirement extension");
                              end;
                           else
                              Check (Existing = Expected, "task conflict: " & Id);
                           end if;
                        end;
                     end loop;
               end;
            else
               Change := F.Stores.No_Changes;
               F.Tasks.Create (Native, Change, Fields, "user", "phase12:" & Id, New_Id, Status);
               Must ("create task " & Id);
               F.Stores.Commit (Native, Change, Status);
               Must ("commit task");
               Task_Ids.Include (Id, To_String (New_Id));
            end if;
         end;
      end loop;
      for Index in 1 .. Document.Length (Task_Nodes) loop
         declare
            Node : constant D.Node := Document.Element (Task_Nodes, Index);
            Id : constant String := Field (Node, "id");
            Dependencies : constant D.Node := Document.Member (Node, "dependencies");
            Requirements : constant D.Node := Document.Member (Node, "requirements");
            Value : F.Records.Item;
         begin
            for Number in 1 .. Document.Length (Dependencies) loop
               declare
                  Other : constant String := Task_Ids (Document.As_String (Document.Element (Dependencies, Number)));
               begin
                  F.Tasks.Definition (Native, Task_Ids (Id), Value, Status);
                  Must ("read dependencies");
                  if Ada.Strings.Fixed.Index (ASCII.LF & F.Records.Get (Value, "depends_on") & ASCII.LF,
                                             ASCII.LF & Other & ASCII.LF) = 0
                  then
                     Change := F.Stores.No_Changes;
                     F.Tasks.Add_Dependency (Native, Change, Task_Ids (Id), Other, Status);
                     Must ("add native dependency");
                     F.Stores.Commit (Native, Change, Status);
                     Must ("commit dependency");
                  end if;
               end;
            end loop;
            for Number in 1 .. Document.Length (Requirements) loop
               declare
                  Requirement : constant String :=
                    Requirement_Ids (Document.As_String (Document.Element (Requirements, Number)));
                  Links : constant F.Name_Lists.Vector :=
                    F.Intent.Links (Native, F.Intent.Requirement, Requirement, F.Intent.Task_Link);
               begin
                  if not Links.Contains (Task_Ids (Id)) then
                     Change := F.Stores.No_Changes;
                     F.Intent.Link (Native, Change, F.Intent.Requirement, Requirement,
                                    F.Intent.Task_Link, Task_Ids (Id), Status);
                     Must ("link native requirement");
                     F.Stores.Commit (Native, Change, Status);
                     Must ("commit requirement link");
                  end if;
               end;
            end loop;
         end;
      end loop;
   end Register;

   procedure Repair_Duplicates is
      Seen : Sets.Set;
      Change : F.Stores.Transaction;
   begin
      --  Explicit repair of the initial adapter's field-prefix defect; native history is retained.
      for Native_Id of F.Tasks.List (Native) loop
         declare
            Value : F.Records.Item;
         begin
            F.Tasks.Definition (Native, Native_Id, Value, Status);
            Must ("read registration repair candidate");
            declare
               Id : constant String := Task_Field (Value, "phase12_id");
            begin
               if Id /= "" and then F.Tasks.State_Of (Native, Native_Id) not in "rejected" | "cancelled" then
                  if Seen.Contains (Id) then
                     Check (F.Tasks.State_Of (Native, Native_Id) = "candidate"
                            and then F.Records.Get (Value, "origin") = "phase12:" & Id,
                            "repair refuses active or unrelated duplicate tasks");
                     Change := F.Stores.No_Changes;
                     F.Tasks.Move (Native, Change, Native_Id, "rejected", "duplicate registration field-prefix defect",
                                   Status => Status, Actor => F.Transitions.User);
                     Must ("reject accidental duplicate");
                     F.Stores.Commit (Native, Change, Status);
                     Must ("persist registration repair");
                  else
                     Seen.Insert (Id);
                  end if;
               end if;
            end;
         end;
      end loop;
   end Repair_Duplicates;

   procedure Start_Task (Id : String) is
      Change : F.Stores.Transaction;
      Native_Id : constant String := Task_Ids (Id);
   begin
      if F.Tasks.State_Of (Native, Native_Id) = "candidate" then
         Change := F.Stores.No_Changes;
         F.Tasks.Move (Native, Change, Native_Id, "accepted", "operator programme", Status => Status,
                       Actor => F.Transitions.User);
         Must ("accept task");
         F.Stores.Commit (Native, Change, Status);
         Must ("commit task acceptance");
      end if;
      if F.Tasks.State_Of (Native, Native_Id) = "accepted" then
         Change := F.Stores.No_Changes;
         F.Tasks.Move (Native, Change, Native_Id, "running", "validate programme", Status => Status);
         Must ("start task verification generation");
         F.Stores.Commit (Native, Change, Status);
         Must ("commit task start");
      end if;
   end Start_Task;

   procedure Verify_Producer (Project, Revision : String; Probe : Boolean := False) is
      Profile : constant String := (if Probe then "phase12_toolchain_probe" else Producer_Profile);
      Definition : constant String :=
        (if Probe then "context[timeout=60, keep=whole]: alr exec -- gnatls --version"
         & ASCII.LF & "template[timeout=120, keep=whole] in tests: alr exec -- bin/tests test --only "
         & "'command line and generation : init starts a project'"
         else Producer_Definition);
      Root : constant String := Ada.Directories.Full_Name (Project);
      Recovery : F.Stores.Recovery_Report;
      Current : F.Records.Item;
      Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Configuration_Revision : Natural;
      Change : F.Stores.Transaction;
      Evidence : Unbounded_String;
      Passed : Boolean;

      procedure Check_Source is
         View : constant F.Git.Status_Report := F.Git.Status_Of (Root);
         Repo : constant Version.Repository.Repository_Handle := Version.Repository.Open_Git_Dir
           (Version.Repository.Resolve_Git_Dir (Root));
         Head : constant String := Version.Refs.Current_Commit_Id (Repo);
      begin
         Check (View.Found and then View.Changes.Is_Empty, "producer source must remain clean");
         Check (Head = Revision,
                "producer revision does not match the requested binding: expected " & Revision
                & "; observed " & Head);
      end Check_Source;
   begin
      Check (Revision'Length = 40
             and then (for all C of Revision => C in '0' .. '9' | 'a' .. 'f'),
             "producer revision must be an exact lowercase Git commit");
      Check (Ada.Directories.Simple_Name (Root) = "model_runner"
             and then F.Git.Top_Level (Root) = Root,
             "only the model_runner repository root has a supported producer check contract");
      Check_Source;
      Check (F.Stores.Is_Initialized (Root), "producer native workflow is not initialized");
      Stable_Producer_Environment;
      F.Stores.Open (Native, Root, Recovery, Status);
      Must ("open producer native workflow");
      F.Configurations.Read (Native, Current, Status);
      Must ("read producer verification configuration");
      declare
         Source : constant F.Repository.Graph := F.Repository.Now (Native);
      begin
         Check (F.Repository.Unread_Count (Source) = 0,
                "producer source snapshot is incomplete: "
                & (if F.Repository.Unread_Count (Source) = 0 then ""
                   else F.Repository.Unread_At (Source, 1)));
      end;
      Check (F.Lines_Of (F.Records.Get (Current, "set.execution.allowed")).Contains ("alr"),
             "producer policy does not authorize the Alire release checker");
      if F.Records.Get (Current, "profile." & Profile) = "" then
         Changes.Include ("profile." & Profile, Definition);
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Profile);
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan producer verification profile");
         F.Configurations.Reconfigure (Native, Planned, Configuration_Revision, Status);
         Must ("record producer verification profile");
      else
         Check (F.Records.Get (Current, "profile." & Profile) = Definition,
                "existing producer verification profile has a different contract");
      end if;
      Check_Source;
      Change := F.Stores.No_Changes;
      F.Verification.Run_Profile (Native, Change, Profile, "", Evidence, Passed, Status);
      Must ("run producer-owned release checks");
      F.Stores.Commit (Native, Change, Status);
      Must ("retain producer verification evidence");
      Check_Source;
      Check (Passed, "producer release checks failed: " & To_String (Evidence));
      declare
         Applicability : constant F.Verification.Applicability_Report :=
           F.Verification.Applicable (Native, To_String (Evidence));
         use type F.Verification.Applicability;
      begin
         Check (Applicability.Kind = F.Verification.Current,
                "producer verification " & To_String (Evidence) & " is not applicable: "
                & F.Verification.Kind_Said (Applicability.Kind));
      end;
      if Probe then
         Ada.Text_IO.Put_Line ("producer context probe is current: " & To_String (Evidence));
      else
         Ada.Text_IO.Put_Line
        ("{""schema_version"":1,""kind"":""phase12-producer-verification"","
         & """repository"":""model_runner"",""commit"":""" & Revision & ""","
         & """profile"":""" & Profile & """,""verification_id"":""" & To_String (Evidence) & """}");
      end if;
      F.Stores.Close (Native);
   end Verify_Producer;

   procedure Resolve_Producer
     (Project, Reference : String; Reference_Is_Text : Boolean := False)
   is
      Root : constant String := Ada.Directories.Full_Name (Project);
      Error : Jsonlib.Errors.Error_Info;
      Recovery : F.Stores.Recovery_Report;
      Settings, Evidence : F.Records.Item;
      use type F.Verification.Applicability;
      Producer_Document : D.Document;

      function Producer_Field (Parent : D.Node; Key : String) return String is
        (Producer_Document.As_String (Producer_Document.Member (Parent, Key)));
   begin
      Jsonlib.Parsers.Parse
        ((if Reference_Is_Text then Reference else Read_Text (Reference)), Producer_Document, Error,
         (Max_Depth => 4, Max_Length => 16_384, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Check (not Jsonlib.Errors.Failed (Error), "producer reference is not strict JSON");
      Check (Producer_Document.Kind (Producer_Document.Root) = D.Object_Value
             and then Producer_Document.Length (Producer_Document.Root) = 6,
             "producer reference must contain exactly the six schema-1 fields");
      Check (Producer_Document.As_Integer (Producer_Document.Member (Producer_Document.Root, "schema_version")) = 1,
             "unsupported producer reference schema");
      Check (Producer_Field (Producer_Document.Root, "kind") = "phase12-producer-verification"
             and then Producer_Field (Producer_Document.Root, "repository") = "model_runner"
             and then Producer_Field (Producer_Document.Root, "profile") = Producer_Profile,
             "unsupported producer reference contract");
      declare
         Revision : constant String := Producer_Field (Producer_Document.Root, "commit");
         Id : constant String := Producer_Field (Producer_Document.Root, "verification_id");

         procedure Check_Source is
            View : constant F.Git.Status_Report := F.Git.Status_Of (Root);
            Repo : constant Version.Repository.Repository_Handle := Version.Repository.Open_Git_Dir
              (Version.Repository.Resolve_Git_Dir (Root));
         begin
            Check (View.Found and then View.Changes.Is_Empty, "producer source must remain clean");
            Check (Version.Refs.Current_Commit_Id (Repo) = Revision,
                   "producer revision does not match the requested binding");
         end Check_Source;
      begin
         Check (Revision'Length = 40
                and then (for all C of Revision => C in '0' .. '9' | 'a' .. 'f'),
                "producer revision must be an exact lowercase Git commit");
         Check (Id'Length >= 10 and then Id (Id'First .. Id'First + 3) = "VER-"
                and then (for all C of Id (Id'First + 4 .. Id'Last) => C in '0' .. '9'),
                "producer reference must name a native verification record");
         Check (Ada.Directories.Simple_Name (Root) = "model_runner" and then F.Git.Top_Level (Root) = Root,
                "only the model_runner repository root has a supported producer check contract");
         Check_Source;
         Check (F.Stores.Is_Initialized (Root), "producer native workflow is not initialized");
         Stable_Producer_Environment;
         F.Stores.Open (Native, Root, Recovery, Status);
         Must ("open producer native workflow");
         F.Configurations.Read (Native, Settings, Status);
         Must ("read producer verification configuration");
         Check (F.Lines_Of (F.Records.Get (Settings, "set.execution.allowed")).Contains ("alr"),
                "producer policy no longer authorizes the Alire release checker");
         Check (F.Records.Get (Settings, "profile." & Producer_Profile) = Producer_Definition,
                "producer verification profile has a different contract");
         F.Stores.Read (Native, F.Verification_Area, Id, Evidence, Status);
         Must ("resolve producer verification record");
         Check (F.Records.Get (Evidence, "profile") = Producer_Profile
                and then F.Records.Get (Evidence, "task") = ""
                and then F.Records.Get (Evidence, "passed") = "true",
                "producer verification record did not pass the required release contract");
         declare
            Applicability : constant F.Verification.Applicability_Report := F.Verification.Applicable (Native, Id);
         begin
            if Applicability.Kind /= F.Verification.Current then
               for Reason of Applicability.Reasons loop Ada.Text_IO.Put_Line (Reason); end loop;
            end if;
            Check (Applicability.Kind = F.Verification.Current,
                   "producer verification no longer applies to its current source or environment");
         end;
         Check (not F.Verification.Found_No_Tests (Native, Id), "producer verification found no tests");
         Check (F.Verification.Latest (Native, "", Producer_Profile) = Id,
                "producer reference has been superseded by a later release check");
         Check_Source;
         Ada.Text_IO.Put_Line ("producer verification resolves: " & Revision & " " & Id);
      end;
      F.Stores.Close (Native);
   end Resolve_Producer;

   procedure Check_Baseline_Bindings (Parent, Proof_Path : String) is
      Root : constant String := Ada.Directories.Full_Name (Parent);
      Inputs : constant Phase12_Baseline.Bindings := Phase12_Baseline.Parse (Read_Text (Proof_Path));

      procedure Check_Sources is
      begin
         for Producer in Phase12_Baseline.Producer_Id loop
            declare
               Name : constant String := Phase12_Baseline.Name (Producer);
               Path : constant String := GNAT.OS_Lib.Normalize_Pathname
                 (Root & "/" & Name, Resolve_Links => True);
            begin
               Check (Ada.Directories.Exists (Path), "missing baseline producer: " & Name);
               Check (Ada.Directories.Simple_Name (Path) = Name,
                      "baseline producer has a different repository name: " & Name);
               Check (F.Git.Top_Level (Path) = Path, "baseline producer is not a repository root: " & Name);
               declare
                  View : constant F.Git.Status_Report := F.Git.Status_Of (Path);
                  Repo : constant Version.Repository.Repository_Handle := Version.Repository.Open_Git_Dir
                    (Version.Repository.Resolve_Git_Dir (Path));
               begin
                  Check (View.Found, "baseline producer Git status is unreadable: " & Name);
                  if not View.Changes.Is_Empty then
                     Ada.Text_IO.Put_Line ("baseline source changes: " & Name);
                     for Index in View.Changes.First_Index ..
                       Natural'Min (View.Changes.Last_Index, View.Changes.First_Index + 19)
                     loop
                        Ada.Text_IO.Put_Line (View.Changes (Index));
                     end loop;
                  end if;
                  Check (View.Found and then View.Changes.Is_Empty,
                         "baseline producer source must remain clean: " & Name);
                  Check (Version.Refs.Current_Commit_Id (Repo) = To_String (Inputs.Revisions (Producer)),
                         "baseline producer revision mismatch: " & Name);
               end;
            end;
         end loop;
      end Check_Sources;
   begin
      Check_Sources;
      Resolve_Producer
        (GNAT.OS_Lib.Normalize_Pathname (Root & "/model_runner", Resolve_Links => True),
         To_String (Inputs.Model_Runner_Reference), Reference_Is_Text => True);
      Check_Sources;
      Ada.Text_IO.Put_Line
        ("baseline source bindings and native runner reference resolve; remaining producer gates pending");
   end Check_Baseline_Bindings;

   procedure Check_Baseline_Evidence
     (Parent, Proof_Path : String; Component : Boolean := False) is
      Root : constant String := Ada.Directories.Current_Directory;
      Proof : constant String :=
        (if Component then "docs/phase12/component-proof.json" else "docs/phase12/baseline-proof.json");
      Inventory : constant String :=
        (if Component then "docs/phase12/component-evidence.sha256" else "docs/phase12/baseline-evidence.sha256");
      Outcome : F.Execution.Outcome;
      Arguments : F.Name_Lists.Vector;
   begin
      --  This fixed, committed receipt inventory is outside an audit writer's authority.
      --  It binds the proof itself, the independently executed owner gates, complete coverage
      --  inventories and the real-model qualification. Caller-supplied verdicts are not read.
      Check (Ada.Directories.Full_Name (Proof_Path) = Root & "/" & Proof,
             "baseline evidence requires the committed proof location");
      Check_Baseline_Bindings (Parent, Proof_Path);
      Check (Ada.Directories.Exists (Root & "/" & Inventory),
             "baseline qualification receipt inventory is missing");
      if Component then
         declare
            Count : Natural := 0;
         begin
            for Line of F.Lines_Of (Read_Text (Inventory)) loop
               if Line'Length = 66 + Proof'Length
                 and then Line (Line'First + 64 .. Line'First + 65) = "  "
                 and then Line (Line'First + 66 .. Line'Last) = Proof
               then
                  Count := Count + 1;
               end if;
            end loop;
            Check (Count = 1, "component inventory must bind its exact proof once");
         end;
      end if;
      Ada.Directories.Create_Path (Root & "/obj/phase12-baseline-verification");
      Arguments.Append ("--strict");
      Arguments.Append ("--check");
      Arguments.Append (Inventory);
      F.Execution.Run_Harness
        (Project => "", Program => "sha256sum", Arguments => Arguments, Directory => Root,
         Output => Root & "/obj/phase12-baseline-verification/receipts.log", Timeout => 180,
         Result => Outcome);
      Check (Outcome.Started and then not Outcome.Timed_Out and then not Outcome.Cancelled
             and then Outcome.Exit_Status = 0,
             "baseline qualification receipt integrity failed: " & To_String (Outcome.Output));
      Check_Baseline_Bindings (Parent, Proof_Path);
      Ada.Text_IO.Put_Line ("frozen baseline producer qualification receipts verified");
   end Check_Baseline_Evidence;

   procedure Check_Component_Audit (Parent, Proof_Path, Id : String) is
      Inputs : constant Phase12_Baseline.Bindings := Phase12_Baseline.Parse (Read_Text (Proof_Path));
      Audit : constant String := Read_Text (Component_Document (Id));
   begin
      Check_Baseline_Evidence (Parent, Proof_Path, Component => True);
      Check (Ada.Strings.Fixed.Index (Audit, Id) > 0, "component audit does not name its programme task");
      for Producer in Phase12_Baseline.Producer_Id loop
         Check (Ada.Strings.Fixed.Index (Audit, To_String (Inputs.Revisions (Producer))) > 0,
                "component audit omits the full revision of " & Phase12_Baseline.Name (Producer));
      end loop;
      Check (Ada.Strings.Fixed.Index (Audit, "production") > 0,
             "component audit omits its production qualification limitations");
      Ada.Text_IO.Put_Line ("component audit and immutable producer receipts verified: " & Id);
   end Check_Component_Audit;

   procedure Verify_Baseline
     (Project, Parent : String; Component : Boolean := False) is
      Root : constant String := Ada.Directories.Full_Name (Project);
      Producers : constant String := Ada.Directories.Full_Name (Parent);
      Profile : constant String :=
        (if Component then "phase12_components_frozen" else "phase12_baseline_frozen");
      Definition : constant String := "receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
        & (if Component then "check-component-evidence '" else "check-baseline-evidence '") & Producers
        & (if Component then "' docs/phase12/component-proof.json" else "' docs/phase12/baseline-proof.json");
      Recovery : F.Stores.Recovery_Report;
      Current : F.Records.Item;
      Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Evidence : Unbounded_String;
      Passed : Boolean;
   begin
      Check (Root = Ada.Directories.Current_Directory, "baseline verification must run from its programme root");
      Check ((for all C of Producers => C >= ' ' and then C /= '''), "unsupported producer parent spelling");
      Check (F.Stores.Is_Initialized (Root), "baseline programme is not initialized");
      F.Stores.Open (Native, Root, Recovery, Status);
      Must ("open baseline programme");
      F.Configurations.Read (Native, Current, Status);
      Must ("read baseline verification configuration");
      if F.Records.Get (Current, "profile." & Profile) = "" then
         Changes.Include ("profile." & Profile, Definition);
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Profile);
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan independent baseline verification profile");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record independent baseline verification profile");
      else
         Check (F.Records.Get (Current, "profile." & Profile) = Definition,
                "existing baseline profile has a different binding");
      end if;
      Change := F.Stores.No_Changes;
      F.Verification.Run_Profile (Native, Change, Profile, "", Evidence, Passed, Status);
      Must ("run independent baseline receipt verification");
      F.Stores.Commit (Native, Change, Status);
      Must ("retain baseline receipt verification");
      Check (Passed, "baseline receipt verification failed: " & To_String (Evidence));
      declare
         Applicability : constant F.Verification.Applicability_Report :=
           F.Verification.Applicable (Native, To_String (Evidence));
         use type F.Verification.Applicability;
      begin
         Check (Applicability.Kind = F.Verification.Current, "baseline verification is already stale");
      end;
      Ada.Text_IO.Put_Line ("baseline receipt verification current: " & To_String (Evidence));
      Ada.Text_IO.Put_Line ("programme task completion and its seven gates remain separate");
      F.Stores.Close (Native);
   end Verify_Baseline;

   procedure Check_Safety_Inventory is
      Lines : constant F.Name_Lists.Vector := F.Lines_Of (Read_Text (Safety_Inventory));
      Seen : Sets.Set;
   begin
      Check (Lines.Length = 2, "safety inventory must bind exactly the reviewed index and component proof");
      for Line of Lines loop
         Check (Line'Length > 66 and then Line (Line'First + 64 .. Line'First + 65) = "  ",
                "safety inventory requires canonical SHA-256 entries");
         declare
            Path : constant String := Line (Line'First + 66 .. Line'Last);
            Hash : constant String := Line (Line'First .. Line'First + 63);
         begin
            Check (Path in Safety_Index | "docs/phase12/component-proof.json" and then not Seen.Contains (Path),
                   "safety inventory contains an unknown or duplicate binding");
            Check (Hash = GNAT.SHA256.Digest (Read_Text (Path)), "reviewed safety evidence changed: " & Path);
            Seen.Insert (Path);
         end;
      end loop;
   end Check_Safety_Inventory;

   procedure Check_Safety_Evidence (Parent, Proof, Index : String) is
      Root : constant String := Ada.Directories.Current_Directory;
   begin
      Check (Ada.Directories.Full_Name (Index) = Root & "/" & Safety_Index
             and then Ada.Directories.Full_Name (Proof) = Root & "/docs/phase12/component-proof.json",
             "safety evidence requires its protected programme locations");
      Check_Safety_Inventory;
      Phase12_Safety.Verify (Index, Phase12_Baseline.Parse (Read_Text (Proof)), Parent);
      Check_Baseline_Evidence (Parent, Proof, Component => True);
   end Check_Safety_Evidence;

   procedure Check_Safety_Audit (Parent, Proof, Index : String) is
      Inputs : constant Phase12_Baseline.Bindings := Phase12_Baseline.Parse (Read_Text (Proof));
      Audit : constant String := Read_Text (Safety_Document);
   begin
      Check_Safety_Evidence (Parent, Proof, Index);
      Check (Ada.Strings.Fixed.Index (Audit, Safety_Id) > 0, "safety audit omits its programme identity");
      for Owner in Phase12_Baseline.Producer_Id loop
         Check (Ada.Strings.Fixed.Index (Audit, To_String (Inputs.Revisions (Owner))) > 0,
                "safety audit omits an exact current producer revision");
      end loop;
      for Ordinal in 1 .. 16 loop
         declare
            Id : constant String := "SAFE-" & (if Ordinal < 10 then "0" else "")
              & Ada.Strings.Fixed.Trim (Ordinal'Image, Ada.Strings.Both);
         begin
            Check (Ada.Strings.Fixed.Index (Audit, Id) > 0, "safety audit omits retained scenario: " & Id);
         end;
      end loop;
      for Required of F.Name_Lists.Vector'
        (["scope=rejected", "impact=missing", "integrated=false", "production",
          "3fff3fb1ea8b8e1019e0e7adab6d4c4ecd05d4a5"])
      loop
         Check (Ada.Strings.Fixed.Index (Audit, Required) > 0,
                "safety audit omits its negative outcome, historical runtime or production limitations");
      end loop;
      Ada.Text_IO.Put_Line ("sixteen safety scenarios and captured audit independently verified");
   end Check_Safety_Audit;

   procedure Prepare_Safety_Audit is
      Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
      Parent : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
      Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
      Definition : constant String := "receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
        & "check-safety-audit '" & Parent & "' docs/phase12/component-proof.json " & Safety_Index;
      Current : F.Records.Item;
      Values, Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Fields : F.Tasks.Field_Map;
      Selected : Unbounded_String;

      procedure Prerequisites is
         Task_Definition : F.Records.Item;
         Seen : Sets.Set;
      begin
         Selected := Null_Unbounded_String;
         for Id of F.Tasks.List (Native) loop
            F.Tasks.Definition (Native, Id, Task_Definition, Status);
            Must ("read safety prerequisite identity");
            if Task_Field (Task_Definition, "phase12_id") = Safety_Id
              and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
            then
               Check (Length (Selected) = 0, "safety task identity is ambiguous");
               Selected := To_Unbounded_String (Id);
               Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Safety_Kind,
                      "safety admission cannot replace an unrelated task kind");
               Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length = 15,
                      "safety audit must retain all fifteen component prerequisites");
               for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
                  Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                         "safety audit waits for an incomplete native component");
                  declare
                     Definition : F.Records.Item;
                  begin
                     F.Tasks.Definition (Native, Dependency, Definition, Status);
                     Must ("read exact safety prerequisite component");
                     Check (Is_Component_Id (Task_Field (Definition, "phase12_id"))
                            and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                            "safety prerequisite is duplicated or not a qualified component");
                     Seen.Insert (Task_Field (Definition, "phase12_id"));
                  end;
               end loop;
            end if;
         end loop;
         Check (Length (Selected) > 0, "safety programme task is not registered");
         Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
                "safety admission requires an idle unexecuted task");
         F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
         Must ("read unexecuted safety generation");
         Check (F.Records.Get (Task_Definition, "generation") = "0",
                "safety admission cannot reset an execution generation");
      end Prerequisites;

      procedure Existing_Authority is
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read existing safety admission authority");
         Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
                and then F.Records.Get (Current, "scalar.work.model") = Model,
                "safety admission requires unchanged generic write denial and the qualified model");
         Check (Safety_Profile_Definition (Current) = Definition,
                "safety admission differs from the prequalified producer binding");
         for Cursor in Values.Iterate loop
            declare
               Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
               Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
            begin
               Check (not F.Records.Has (Current, Name)
                      or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                      "safety audit configuration conflict: " & Name);
            end;
         end loop;
      end Existing_Authority;

      procedure Apply is
      begin
         if Changes.Is_Empty then return; end if;
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded safety configuration");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded safety configuration");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read prepared safety configuration");
      end Apply;
   begin
      Check (Root = Ada.Directories.Current_Directory, "safety preparation must run in its programme root");
      Check (Ada.Directories.Exists (Model), "qualified safety audit model is absent");
      Validate (Ada.Command_Line.Argument (2));
      F.Stores.Open_To_Read (Native, Root, Status);
      Must ("open read-only safety admission preflight");
      Prerequisites;
      F.Configurations.Read (Native, Current, Status);
      Must ("read safety admission kind contract");
      Values.Include ("task_kind." & Safety_Kind, F.Records.Get (Current, "task_kind.phase12_program"));
      Values.Include ("profile." & Safety_Kind, Definition);
      Values.Include ("scalar.task.profile." & Safety_Kind, Safety_Kind);
      Values.Include ("scalar.task.max_seconds." & Safety_Kind, "1200");
      Values.Include ("map.model." & Safety_Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      Values.Include ("set.task.gates." & Safety_Kind, Programme_Gates);
      Values.Include ("scalar.task.isolation." & Safety_Kind, "project");
      Values.Include ("map.permission.kind." & Safety_Kind & ".write_source", "roots=" & Safety_Document);
      Values.Include ("map.permission.kind." & Safety_Kind & ".read_source",
                      "roots=" & Safety_Document & "|docs/phase12/component-proof.json|" & Safety_Index);
      Values.Include ("map.permission.kind." & Safety_Kind & ".run_tests", "profiles=" & Safety_Kind);
      for Capability of F.Name_Lists.Vector'
        (["write_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Values.Include ("map.permission.kind." & Safety_Kind & "." & Capability, "off");
      end loop;
      Existing_Authority;
      F.Stores.Close (Native);
      Check_Safety_Evidence (Parent, "docs/phase12/component-proof.json", Safety_Index);
      Verify_Baseline (Root, Parent, Component => True);
      Open_Project (Root, Ada.Command_Line.Argument (4));
      Register;
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "task_kind." & Safety_Kind) then
         Changes.Include ("task_kind." & Safety_Kind, Values ("task_kind." & Safety_Kind));
         Apply;
      end if;
      if not F.Records.Has (Current, "profile." & Safety_Kind) then
         Changes.Include ("profile." & Safety_Kind, Definition);
      end if;
      if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Safety_Kind) then
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Safety_Kind);
      end if;
      Apply;
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
         begin
            if not F.Records.Has (Current, Name) then
               Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
            end if;
         end;
      end loop;
      Apply;
      Check_Safety_Authority (Current);
      Safety_Input (Fields);
      Fields.Include
        ("notes", "Record the independently checked sixteen safety scenarios in " & Safety_Document
         & ". Read " & Safety_Index & " directly. Read docs/phase12/component-proof.json directly. "
         & "List SAFE-01 through "
         & "SAFE-16, five exact current producer revisions, the native producer reference and the historical "
         & "model runtime 3fff3fb1ea8b8e1019e0e7adab6d4c4ecd05d4a5. This is a document audit, not a coding "
         & "candidate or new self-maintenance attempt. Retain the actual rejected scope, missing Impact and "
         & "authority denial. Include these literal labels: scope=rejected; impact=missing; integrated=false. "
         & "State that these controlled fixtures and historical model executions provide no production project, "
         & "remediation or scheduled-day credit. Write only this audit document and finish. Do not modify proof, "
         & "index, inventories, source, tests, configuration or native state. Do not run manual verification or "
         & "change the accepted candidate scope. The native harness independently verifies all evidence and "
         & "captures this single document change. No production activation is authorized.");
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
      Must ("bind safety audit to independently qualified evidence");
      if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
         F.Tasks.Move (Native, Change, To_String (Selected), "accepted", "qualified bounded safety receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified safety audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit safety audit definition and acceptance together");
      Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded safety audit is not natively ready");
      Check_Consistency;
      Ada.Text_IO.Put_Line ("safety audit ready: " & To_String (Selected) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare_Safety_Audit;

   procedure Prepare_Config_Audit is
      Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
      Proof : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
      Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
      Definition : constant String := Config_Profile_Definition;
      Owner_Definition : constant String := Config_Profile_Definition (Owner_Only => True);
      Checked : Phase12_Config.Binding;
      Current : F.Records.Item;
      Values, Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Fields : F.Tasks.Field_Map;
      Selected : Unbounded_String;

      procedure Prerequisites is
         Task_Definition : F.Records.Item;
         Seen : Sets.Set;
      begin
         Selected := Null_Unbounded_String;
         for Id of F.Tasks.List (Native) loop
            F.Tasks.Definition (Native, Id, Task_Definition, Status);
            Must ("read configuration prerequisite identity");
            if Task_Field (Task_Definition, "phase12_id") = Config_Id
              and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
            then
               Check (Length (Selected) = 0, "configuration task identity is ambiguous");
               Selected := To_Unbounded_String (Id);
               Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Config_Kind,
                      "configuration admission cannot replace an unrelated task kind");
               Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length = 1,
                      "configuration audit must retain the completed native safety prerequisite");
               for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
                  Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                         "configuration audit waits for an incomplete native safety audit");
                  declare
                     Definition : F.Records.Item;
                  begin
                     F.Tasks.Definition (Native, Dependency, Definition, Status);
                     Must ("read exact configuration prerequisite component");
                     Check (Task_Field (Definition, "phase12_id") = Safety_Id
                            and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                            "configuration prerequisite is not the unique native safety audit");
                     Check (Dependency = "TASK-019"
                            and then F.Records.Get (Definition, "kind") = Safety_Kind
                            and then F.Tasks.Gate_Names (Native, Safety_Kind).Length = 7,
                            "configuration prerequisite requires the exact seven-gate native safety audit");
                     declare
                        Runtime, Invocation : F.Records.Item;
                     begin
                        F.Stores.Read (Native, F.Tasks_Area, Dependency & ".state", Runtime, Status);
                        Must ("read exact completed safety generation");
                        F.Stores.Read (Native, F.Invocations_Area, "INV-000022", Invocation, Status);
                        Must ("read actual prerequisite model invocation");
                        Check (F.Records.Get (Runtime, "generation") = "1"
                               and then F.Records.Get (Runtime, "changed_files") = Safety_Document
                               and then F.Records.Get (Invocation, "schema_id") = "model.invocation"
                               and then F.Records.Get (Invocation, "task") = Dependency
                               and then F.Records.Get (Invocation, "generation") = "1"
                               and then F.Records.Get (Invocation, "state") = "completed"
                               and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result"),
                               "configuration prerequisite differs from retained actual native safety work");
                     end;
                     Seen.Insert (Task_Field (Definition, "phase12_id"));
                  end;
               end loop;
            end if;
         end loop;
         Check (Length (Selected) > 0, "configuration programme task is not registered");
         Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
                "configuration admission requires an idle unexecuted task");
         F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
         Must ("read unexecuted configuration generation");
         Check (F.Records.Get (Task_Definition, "generation") = "0",
                "configuration admission cannot reset an execution generation");
      end Prerequisites;

      procedure Existing_Authority is
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read existing configuration admission authority");
         Check_Safety_Authority (Current);
         Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
                and then F.Records.Get (Current, "scalar.work.model") = Model,
                "configuration admission requires unchanged generic write denial and the qualified model");
         Check (Config_Profile_Definition = Definition,
                "configuration admission differs from the prequalified producer binding");
         for Cursor in Values.Iterate loop
            declare
               Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
               Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
            begin
               Check (not F.Records.Has (Current, Name)
                      or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                      "configuration audit configuration conflict: " & Name);
            end;
         end loop;
      end Existing_Authority;

      procedure Apply is
      begin
         if Changes.Is_Empty then return; end if;
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded configuration configuration");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded configuration configuration");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read prepared configuration configuration");
      end Apply;
   begin
      Check (Root = Ada.Directories.Current_Directory, "configuration preparation must run in its programme root");
      Check (Proof = Root & "/" & Config_Proof, "configuration proof must use its protected programme path");
      Check (Ada.Directories.Exists (Model), "qualified configuration audit model is absent");
      Validate (Ada.Command_Line.Argument (2));
      F.Stores.Open_To_Read (Native, Root, Status);
      Must ("open read-only configuration admission preflight");
      Prerequisites;
      F.Configurations.Read (Native, Current, Status);
      Must ("read configuration admission kind contract");
      Values.Include ("task_kind." & Config_Kind, F.Records.Get (Current, "task_kind.phase12_program"));
      Values.Include ("profile." & Config_Kind, Definition);
      Values.Include ("profile.phase12_config_owner_frozen", Owner_Definition);
      Values.Include ("scalar.task.profile." & Config_Kind, Config_Kind);
      Values.Include ("scalar.task.max_seconds." & Config_Kind, "1200");
      Values.Include ("map.model." & Config_Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      Values.Include ("set.task.gates." & Config_Kind, Programme_Gates);
      Values.Include ("scalar.task.isolation." & Config_Kind, "project");
      Values.Include ("map.permission.kind." & Config_Kind & ".write_source", "roots=" & Config_Document);
      Values.Include ("map.permission.kind." & Config_Kind & ".read_source",
                      "roots=" & Config_Document & "|" & Config_Proof);
      Values.Include ("map.permission.kind." & Config_Kind & ".run_tests", "profiles=" & Config_Kind);
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "write_specs", "run_build", "run_static_analysis", "execute_external_process",
          "create_children",
          "request_integration", "use_network"])
      loop
         Values.Include ("map.permission.kind." & Config_Kind & "." & Capability, "off");
      end loop;
      Existing_Authority;
      F.Stores.Close (Native);
      Checked := Phase12_Config.Verify (Proof);
      Check (Length (Checked.Revision) = 40, "qualified configuration owner revision is absent");
      declare
         Recovery : F.Stores.Recovery_Report;
         Evidence : Unbounded_String;
         Passed : Boolean;
      begin
         F.Stores.Open (Native, Root, Recovery, Status);
         Must ("open independently checked configuration owner context");
         Prerequisites;
         Existing_Authority;
         if not F.Records.Has (Current, "profile.phase12_config_owner_frozen") then
            Changes.Include ("profile.phase12_config_owner_frozen", Owner_Definition);
            if not F.Lines_Of (F.Records.Get (Current, "list.verification.full"))
              .Contains ("phase12_config_owner_frozen")
            then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Current, "list.verification.full")
                                & ASCII.LF & "phase12_config_owner_frozen");
            end if;
            Apply;
         end if;
         Change := F.Stores.No_Changes;
         F.Verification.Run_Profile (Native, Change, "phase12_config_owner_frozen", "", Evidence, Passed, Status);
         Must ("independently verify qualified configuration owner receipt");
         F.Stores.Commit (Native, Change, Status);
         Must ("retain independent configuration owner verification");
         Check (Passed, "qualified configuration owner verification failed: " & To_String (Evidence));
         F.Stores.Close (Native);
      end;
      Open_Project (Root, Ada.Command_Line.Argument (4));
      Register;
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "task_kind." & Config_Kind) then
         Changes.Include ("task_kind." & Config_Kind, Values ("task_kind." & Config_Kind));
         Apply;
      end if;
      if not F.Records.Has (Current, "profile." & Config_Kind) then
         Changes.Include ("profile." & Config_Kind, Definition);
      end if;
      if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Config_Kind) then
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Config_Kind);
      end if;
      Apply;
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
         begin
            if not F.Records.Has (Current, Name) then
               Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
            end if;
         end;
      end loop;
      Apply;
      Check_Config_Authority (Current);
      Config_Input (Fields);
      Fields.Include
        ("notes", "Audit the qualified production configuration in " & Config_Document & ". Read " & Config_Proof
         & " directly. This is a document audit of committed owner code, not implementation work or deployment. "
         & "Include TASK-12B-01, TASK-12A-16, INV-000022, qualified owner revision "
         & To_String (Checked.Revision) & ", evidence manifest " & To_String (Checked.Manifest)
         & ", source fingerprint " & To_String (Checked.Source_Fingerprint) & " and literal coverage 14828/16287. "
         & "Explain strict versioned configuration, exact deployment identities, default Observe onboarding, "
         & "the Disabled, Observe, Supervised and Autonomous modes, conservative resource admission, backup "
         & "and isolated restoration settings, transport references and independent health settings. "
         & "No mode or reference grants operational authority. Include these exact labels: production_credit=false "
         & "and activation_authorized=false. Owner tests and fixtures provide no production project, remediation "
         & "or scheduled-day credit. Write only the audit document and finish. Do not edit proof, source, tests, "
         & "configuration or native state. Do not deploy, send notifications, execute manual verification, "
         & "change model settings or request integration. The native harness independently verifies the owner "
         & "receipt, captures the single real document change and retains all seven completion gates.");
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
      Must ("bind configuration audit to independently qualified evidence");
      if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
         F.Tasks.Move (Native, Change, To_String (Selected), "accepted",
                       "qualified bounded configuration receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified configuration audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit configuration audit definition and acceptance together");
      Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded configuration audit is not natively ready");
      Check_Consistency;
      Ada.Text_IO.Put_Line ("configuration audit ready: " & To_String (Selected) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare_Config_Audit;

   procedure Prepare_Deployment_Audit is
      Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
      Proof : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
      Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
      Definition : constant String := Deployment_Profile_Definition;
      Owner_Definition : constant String := Deployment_Profile_Definition (Owner_Only => True);
      Checked : Phase12_Deployment.Binding;
      Current : F.Records.Item;
      Values, Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Fields : F.Tasks.Field_Map;
      Selected : Unbounded_String;

      procedure Prerequisites is
         Task_Definition : F.Records.Item;
         Seen : Sets.Set;
      begin
         Selected := Null_Unbounded_String;
         for Id of F.Tasks.List (Native) loop
            F.Tasks.Definition (Native, Id, Task_Definition, Status);
            Must ("read deployment prerequisite identity");
            if Task_Field (Task_Definition, "phase12_id") = Deployment_Id
              and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
            then
               Check (Length (Selected) = 0, "deployment task identity is ambiguous");
               Selected := To_Unbounded_String (Id);
               Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Deployment_Kind,
                      "deployment admission cannot replace an unrelated task kind");
               Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length = 1,
                      "deployment audit must retain the completed native B01 prerequisite");
               for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
                  Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                         "deployment audit waits for an incomplete native B01 audit");
                  declare
                     Definition : F.Records.Item;
                  begin
                     F.Tasks.Definition (Native, Dependency, Definition, Status);
                     Must ("read exact deployment prerequisite component");
                     Check (Task_Field (Definition, "phase12_id") = Config_Id
                            and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                            "deployment prerequisite is not the unique native B01 audit");
                     Check (Dependency = "TASK-020"
                            and then F.Records.Get (Definition, "kind") = Config_Kind
                            and then F.Tasks.Gate_Names (Native, Config_Kind).Length = 7,
                            "deployment prerequisite requires the exact seven-gate native B01 audit");
                     declare
                        Runtime, Invocation : F.Records.Item;
                     begin
                        F.Stores.Read (Native, F.Tasks_Area, Dependency & ".state", Runtime, Status);
                        Must ("read exact completed B01 generation");
                        F.Stores.Read (Native, F.Invocations_Area, "INV-000023", Invocation, Status);
                        Must ("read actual prerequisite model invocation");
                        Check (F.Records.Get (Runtime, "generation") = "1"
                               and then F.Records.Get (Runtime, "changed_files") = Config_Document
                               and then F.Records.Get (Invocation, "schema_id") = "model.invocation"
                               and then F.Records.Get (Invocation, "task") = Dependency
                               and then F.Records.Get (Invocation, "generation") = "1"
                               and then F.Records.Get (Invocation, "state") = "completed"
                               and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result"),
                               "deployment prerequisite differs from retained actual native B01 work");
                     end;
                     Seen.Insert (Task_Field (Definition, "phase12_id"));
                  end;
               end loop;
            end if;
         end loop;
         Check (Length (Selected) > 0, "deployment programme task is not registered");
         Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
                "deployment admission requires an idle unexecuted task");
         F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
         Must ("read unexecuted deployment generation");
         Check (F.Records.Get (Task_Definition, "generation") = "0",
                "deployment admission cannot reset an execution generation");
      end Prerequisites;

      procedure Existing_Authority is
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read existing deployment admission authority");
         Check_Config_Authority (Current);
         Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
                and then F.Records.Get (Current, "scalar.work.model") = Model,
                "deployment admission requires unchanged generic write denial and the qualified model");
         Check (Deployment_Profile_Definition = Definition,
                "deployment admission differs from the prequalified producer binding");
         for Cursor in Values.Iterate loop
            declare
               Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
               Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
            begin
               Check (not F.Records.Has (Current, Name)
                      or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                      "deployment audit deployment conflict: " & Name);
            end;
         end loop;
      end Existing_Authority;

      procedure Apply is
      begin
         if Changes.Is_Empty then return; end if;
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded deployment deployment");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded deployment deployment");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read prepared deployment deployment");
      end Apply;
   begin
      Check (Root = Ada.Directories.Current_Directory, "deployment preparation must run in its programme root");
      Check (Proof = Root & "/" & Deployment_Proof, "deployment proof must use its protected programme path");
      Check (Ada.Directories.Exists (Model), "qualified deployment audit model is absent");
      Validate (Ada.Command_Line.Argument (2));
      F.Stores.Open_To_Read (Native, Root, Status);
      Must ("open read-only deployment admission preflight");
      Prerequisites;
      F.Configurations.Read (Native, Current, Status);
      Must ("read deployment admission kind contract");
      Values.Include ("task_kind." & Deployment_Kind, F.Records.Get (Current, "task_kind.phase12_program"));
      Values.Include ("profile." & Deployment_Kind, Definition);
      Values.Include ("profile.phase12_deployment_owner_frozen", Owner_Definition);
      Values.Include ("scalar.task.profile." & Deployment_Kind, Deployment_Kind);
      Values.Include ("scalar.task.max_seconds." & Deployment_Kind, "1200");
      Values.Include ("map.model." & Deployment_Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      Values.Include ("set.task.gates." & Deployment_Kind, Programme_Gates);
      Values.Include ("scalar.task.isolation." & Deployment_Kind, "project");
      Values.Include ("map.permission.kind." & Deployment_Kind & ".write_source", "roots=" & Deployment_Document);
      Values.Include ("map.permission.kind." & Deployment_Kind & ".read_source",
                      "roots=" & Deployment_Document & "|" & Deployment_Proof);
      Values.Include ("map.permission.kind." & Deployment_Kind & ".run_tests", "profiles=" & Deployment_Kind);
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "write_specs", "run_build", "run_static_analysis", "execute_external_process",
          "create_children",
          "request_integration", "use_network"])
      loop
         Values.Include ("map.permission.kind." & Deployment_Kind & "." & Capability, "off");
      end loop;
      Existing_Authority;
      F.Stores.Close (Native);
      Checked := Phase12_Deployment.Verify (Proof);
      Check (Length (Checked.Revision) = 40, "qualified deployment owner revision is absent");
      declare
         Recovery : F.Stores.Recovery_Report;
         Evidence : Unbounded_String;
         Passed : Boolean;
      begin
         F.Stores.Open (Native, Root, Recovery, Status);
         Must ("open independently checked deployment owner context");
         Prerequisites;
         Existing_Authority;
         if not F.Records.Has (Current, "profile.phase12_deployment_owner_frozen") then
            Changes.Include ("profile.phase12_deployment_owner_frozen", Owner_Definition);
            if not F.Lines_Of (F.Records.Get (Current, "list.verification.full"))
              .Contains ("phase12_deployment_owner_frozen")
            then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Current, "list.verification.full")
                                & ASCII.LF & "phase12_deployment_owner_frozen");
            end if;
            Apply;
         end if;
         Change := F.Stores.No_Changes;
         F.Verification.Run_Profile (Native, Change, "phase12_deployment_owner_frozen", "", Evidence, Passed, Status);
         Must ("independently verify qualified deployment owner receipt");
         F.Stores.Commit (Native, Change, Status);
         Must ("retain independent deployment owner verification");
         Check (Passed, "qualified deployment owner verification failed: " & To_String (Evidence));
         F.Stores.Close (Native);
      end;
      Open_Project (Root, Ada.Command_Line.Argument (4));
      Register;
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "task_kind." & Deployment_Kind) then
         Changes.Include ("task_kind." & Deployment_Kind, Values ("task_kind." & Deployment_Kind));
         Apply;
      end if;
      if not F.Records.Has (Current, "profile." & Deployment_Kind) then
         Changes.Include ("profile." & Deployment_Kind, Definition);
      end if;
      if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Deployment_Kind) then
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Deployment_Kind);
      end if;
      Apply;
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
         begin
            if not F.Records.Has (Current, Name) then
               Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
            end if;
         end;
      end loop;
      Apply;
      Check_Deployment_Authority (Current);
      Deployment_Input (Fields);
      Fields.Include
        ("notes", "Audit the qualified deployment inspector in " & Deployment_Document & ". Read " & Deployment_Proof
         & " directly. This is a document audit of committed owner code, not implementation work or deployment. "
         & "Include TASK-12B-02, TASK-12B-01, INV-000023, qualified owner revision "
         & To_String (Checked.Revision) & ", evidence manifest " & To_String (Checked.Manifest)
         & ", source fingerprint " & To_String (Checked.Source_Fingerprint) & " and literal coverage 15184/16671. "
         & "Explain strict explicit deployment evidence, qualified executable SHA-256 identities, persistent UUID "
         & "identities, supported versioned read-only probes, ordinary files and permissions, symbolic and hard "
         & "aliases, refusal of missing or changed inputs, and complete observations without state mutation. "
         & "Include 197 production sources including the optional Improve identity adapter. Distinguish simulated "
         & "test responses from real owner helper and production doctor acceptance. No observation grants authority "
         & "after its inputs change. Include these exact labels: production_credit=false "
         & "and activation_authorized=false. "
         & "Owner tests and fixtures provide no production project, remediation or scheduled-day credit. Write only "
         & "the audit document and finish. Do not edit proof, source, tests, configuration or native state. Do not "
         & "deploy, send notifications, execute manual verification, change model settings or request integration. "
         & "The native harness independently verifies owner evidence, captures the single real document change "
         & "and retains all seven completion gates.");
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
      Must ("bind deployment audit to independently qualified evidence");
      if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
         F.Tasks.Move (Native, Change, To_String (Selected), "accepted",
                       "qualified bounded deployment receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified deployment audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit deployment audit definition and acceptance together");
      Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded deployment audit is not natively ready");
      Check_Consistency;
      Ada.Text_IO.Put_Line ("deployment audit ready: " & To_String (Selected) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare_Deployment_Audit;

   procedure Prepare_Installation_Audit is
      Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
      Proof : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
      Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
      Definition : constant String := Installation_Profile_Definition;
      Owner_Definition : constant String := Installation_Profile_Definition (Owner_Only => True);
      Checked : Phase12_Installation.Binding;
      Current : F.Records.Item;
      Values, Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Fields : F.Tasks.Field_Map;
      Selected : Unbounded_String;

      procedure Prerequisites is
         Task_Definition : F.Records.Item;
         Seen : Sets.Set;
      begin
         Selected := Null_Unbounded_String;
         for Id of F.Tasks.List (Native) loop
            F.Tasks.Definition (Native, Id, Task_Definition, Status);
            Must ("read installation prerequisite identity");
            if Task_Field (Task_Definition, "phase12_id") = Installation_Id
              and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
            then
               Check (Length (Selected) = 0, "installation task identity is ambiguous");
               Selected := To_Unbounded_String (Id);
               Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Installation_Kind,
                      "installation admission cannot replace an unrelated task kind");
               Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length = 1,
                      "installation audit must retain the completed native B02 prerequisite");
               for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
                  Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                         "installation audit waits for an incomplete native B02 audit");
                  declare
                     Definition : F.Records.Item;
                  begin
                     F.Tasks.Definition (Native, Dependency, Definition, Status);
                     Must ("read exact installation prerequisite component");
                     Check (Task_Field (Definition, "phase12_id") = Deployment_Id
                            and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                            "installation prerequisite is not the unique native B02 audit");
                     Check (Dependency = "TASK-021"
                            and then F.Records.Get (Definition, "kind") = Deployment_Kind
                            and then F.Tasks.Gate_Names (Native, Deployment_Kind).Length = 7,
                            "installation prerequisite requires the exact seven-gate native B02 audit");
                     declare
                        Runtime, Invocation : F.Records.Item;
                     begin
                        F.Stores.Read (Native, F.Tasks_Area, Dependency & ".state", Runtime, Status);
                        Must ("read exact completed B02 generation");
                        F.Stores.Read (Native, F.Invocations_Area, "INV-000024", Invocation, Status);
                        Must ("read actual prerequisite model invocation");
                        Check (F.Records.Get (Runtime, "generation") = "1"
                               and then F.Records.Get (Runtime, "changed_files") = Deployment_Document
                               and then F.Records.Get (Invocation, "schema_id") = "model.invocation"
                               and then F.Records.Get (Invocation, "task") = Dependency
                               and then F.Records.Get (Invocation, "generation") = "1"
                               and then F.Records.Get (Invocation, "state") = "completed"
                               and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result"),
                               "installation prerequisite differs from retained actual native B02 work");
                     end;
                     Seen.Insert (Task_Field (Definition, "phase12_id"));
                  end;
               end loop;
            end if;
         end loop;
         Check (Length (Selected) > 0, "installation programme task is not registered");
         Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
                "installation admission requires an idle unexecuted task");
         F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
         Must ("read unexecuted installation generation");
         Check (F.Records.Get (Task_Definition, "generation") = "0",
                "installation admission cannot reset an execution generation");
      end Prerequisites;

      procedure Existing_Authority is
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read existing installation admission authority");
         Check_Deployment_Authority (Current);
         Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
                and then F.Records.Get (Current, "scalar.work.model") = Model,
                "installation admission requires unchanged generic write denial and the qualified model");
         Check (Installation_Profile_Definition = Definition,
                "installation admission differs from the prequalified producer binding");
         for Cursor in Values.Iterate loop
            declare
               Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
               Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
            begin
               Check (not F.Records.Has (Current, Name)
                      or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                      "installation audit installation conflict: " & Name);
            end;
         end loop;
      end Existing_Authority;

      procedure Apply is
      begin
         if Changes.Is_Empty then return; end if;
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded installation installation");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded installation installation");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read prepared installation installation");
      end Apply;
   begin
      Check (Root = Ada.Directories.Current_Directory, "installation preparation must run in its programme root");
      Check (Proof = Root & "/" & Installation_Proof, "installation proof must use its protected programme path");
      Check (Ada.Directories.Exists (Model), "qualified installation audit model is absent");
      Validate (Ada.Command_Line.Argument (2));
      F.Stores.Open_To_Read (Native, Root, Status);
      Must ("open read-only installation admission preflight");
      Prerequisites;
      F.Configurations.Read (Native, Current, Status);
      Must ("read installation admission kind contract");
      Values.Include ("task_kind." & Installation_Kind, F.Records.Get (Current, "task_kind.phase12_program"));
      Values.Include ("profile." & Installation_Kind, Definition);
      Values.Include ("profile.phase12_installation_owner_frozen", Owner_Definition);
      Values.Include ("scalar.task.profile." & Installation_Kind, Installation_Kind);
      Values.Include ("scalar.task.max_seconds." & Installation_Kind, "1200");
      Values.Include ("map.model." & Installation_Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      Values.Include ("set.task.gates." & Installation_Kind, Programme_Gates);
      Values.Include ("scalar.task.isolation." & Installation_Kind, "project");
      Values.Include ("map.permission.kind." & Installation_Kind & ".write_source", "roots=" & Installation_Document);
      Values.Include ("map.permission.kind." & Installation_Kind & ".read_source",
                      "roots=" & Installation_Document & "|" & Installation_Proof);
      Values.Include ("map.permission.kind." & Installation_Kind & ".run_tests", "profiles=" & Installation_Kind);
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "write_specs", "run_build", "run_static_analysis", "execute_external_process",
          "create_children",
          "request_integration", "use_network"])
      loop
         Values.Include ("map.permission.kind." & Installation_Kind & "." & Capability, "off");
      end loop;
      Existing_Authority;
      F.Stores.Close (Native);
      Checked := Phase12_Installation.Verify (Proof);
      Check (Length (Checked.Revision) = 40, "qualified installation owner revision is absent");
      declare
         Recovery : F.Stores.Recovery_Report;
         Evidence : Unbounded_String;
         Passed : Boolean;
      begin
         F.Stores.Open (Native, Root, Recovery, Status);
         Must ("open independently checked installation owner context");
         Prerequisites;
         Existing_Authority;
         if not F.Records.Has (Current, "profile.phase12_installation_owner_frozen") then
            Changes.Include ("profile.phase12_installation_owner_frozen", Owner_Definition);
            if not F.Lines_Of (F.Records.Get (Current, "list.verification.full"))
              .Contains ("phase12_installation_owner_frozen")
            then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Current, "list.verification.full")
                                & ASCII.LF & "phase12_installation_owner_frozen");
            end if;
            Apply;
         end if;
         Change := F.Stores.No_Changes;
         F.Verification.Run_Profile (Native, Change, "phase12_installation_owner_frozen", "", Evidence, Passed, Status);
         Must ("independently verify qualified installation owner receipt");
         F.Stores.Commit (Native, Change, Status);
         Must ("retain independent installation owner verification");
         Check (Passed, "qualified installation owner verification failed: " & To_String (Evidence));
         F.Stores.Close (Native);
      end;
      Open_Project (Root, Ada.Command_Line.Argument (4));
      Register;
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "task_kind." & Installation_Kind) then
         Changes.Include ("task_kind." & Installation_Kind, Values ("task_kind." & Installation_Kind));
         Apply;
      end if;
      if not F.Records.Has (Current, "profile." & Installation_Kind) then
         Changes.Include ("profile." & Installation_Kind, Definition);
      end if;
      if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Installation_Kind) then
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Installation_Kind);
      end if;
      Apply;
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
         begin
            if not F.Records.Has (Current, Name) then
               Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
            end if;
         end;
      end loop;
      Apply;
      Check_Installation_Authority (Current);
      Installation_Input (Fields);
      Fields.Include
        ("notes", "Audit the qualified deployment installation in " & Installation_Document & ". Read "
         & Installation_Proof & " directly. This is a read-only document audit of committed owner code, "
         & "not installation execution or service activation. Include TASK-12B-03, TASK-12B-02, INV-000024, "
         & "qualified owner revision " & To_String (Checked.Revision) & ", evidence manifest "
         & To_String (Checked.Manifest) & ", source fingerprint " & To_String (Checked.Source_Fingerprint)
         & " and literal coverage 15733/17252. Copy this exact standalone binding line into the audit: "
         & "TASK-12B-03 TASK-12B-02 INV-000024 15733/17252 SHA-256 UUID 202 "
         & "coordinator_identity_source=existing-store production_credit=false activation_authorized=false. "
         & "The coordinator UUID is the persistent identity read from the existing coordinator store through "
         & "Storage.Identity; it is never derived from a revision, manifest or source hash. State that plans "
         & "are deterministic for identical complete configuration, policy, evidence, tool bytes and inspected "
         & "environment inputs. Do not claim that revision and manifest alone determine a plan. "
         & "Include 202 production sources, SHA-256 source bindings and UUID "
         & "installation identity. Explain deterministic exported plans, independently selected policy and signed "
         & "install-only authority, expiry and substituted-input refusal, create-only publication, fenced leases, "
         & "existing-state-only opening, durable intent and fsync of adopted files during cancellation recovery. "
         & "Distinguish simulated test operator authority and simulated unit owner responses from real-owner "
         & "inspection and actual reversible isolated filesystem installation and replay. No service is started "
         & "or enabled; no active-release pointer is changed. Include exact labels production_credit=false and "
         & "activation_authorized=false. Owner tests supply no real production project, remediation or "
         & "scheduled-day credit. Write only this audit document and finish. Do not edit proof, source, tests, "
         & "configuration or native state. Do not install, execute manual verification, send notifications, "
         & "change model settings or request integration. The independent native harness verifies owner evidence, "
         & "captures the single real document change and retains all seven completion gates.");
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
      Must ("bind installation audit to independently qualified evidence");
      if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
         F.Tasks.Move (Native, Change, To_String (Selected), "accepted",
                       "qualified bounded installation receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified installation audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit installation audit definition and acceptance together");
      Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded installation audit is not natively ready");
      Check_Consistency;
      Ada.Text_IO.Put_Line ("installation audit ready: " & To_String (Selected) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare_Installation_Audit;

   procedure Prepare_Service_Audit is
      Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
      Proof : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
      Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
      Definition : constant String := Service_Profile_Definition;
      Owner_Definition : constant String := Service_Profile_Definition (Owner_Only => True);
      Checked : Phase12_Service.Binding;
      Current : F.Records.Item;
      Values, Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Fields : F.Tasks.Field_Map;
      Selected : Unbounded_String;

      procedure Prerequisites is
         Task_Definition : F.Records.Item;
         Seen : Sets.Set;
      begin
         Selected := Null_Unbounded_String;
         for Id of F.Tasks.List (Native) loop
            F.Tasks.Definition (Native, Id, Task_Definition, Status);
            Must ("read service prerequisite identity");
            if Task_Field (Task_Definition, "phase12_id") = Service_Id
              and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
            then
               Check (Length (Selected) = 0, "service task identity is ambiguous");
               Selected := To_Unbounded_String (Id);
               Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Service_Kind,
                      "service admission cannot replace an unrelated task kind");
               Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length = 1,
                      "service audit must retain the completed native B03 prerequisite");
               for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
                  Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                         "service audit waits for an incomplete native B03 audit");
                  declare
                     Definition : F.Records.Item;
                  begin
                     F.Tasks.Definition (Native, Dependency, Definition, Status);
                     Must ("read exact service prerequisite component");
                     Check (Task_Field (Definition, "phase12_id") = Installation_Id
                            and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                            "service prerequisite is not the unique native B03 audit");
                     Check (Dependency = "TASK-022"
                            and then F.Records.Get (Definition, "kind") = Installation_Kind
                            and then F.Tasks.Gate_Names (Native, Installation_Kind).Length = 7,
                            "service prerequisite requires the exact seven-gate native B03 audit");
                     declare
                        Runtime, Invocation : F.Records.Item;
                     begin
                        F.Stores.Read (Native, F.Tasks_Area, Dependency & ".state", Runtime, Status);
                        Must ("read exact completed B03 generation");
                        F.Stores.Read (Native, F.Invocations_Area, "INV-000025", Invocation, Status);
                        Must ("read actual prerequisite model invocation");
                        Check (F.Records.Get (Runtime, "generation") = "1"
                               and then F.Records.Get (Runtime, "changed_files") = Installation_Document
                               and then F.Records.Get (Invocation, "schema_id") = "model.invocation"
                               and then F.Records.Get (Invocation, "task") = Dependency
                               and then F.Records.Get (Invocation, "generation") = "1"
                               and then F.Records.Get (Invocation, "state") = "completed"
                               and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result"),
                               "service prerequisite differs from retained actual native B03 work");
                     end;
                     Seen.Insert (Task_Field (Definition, "phase12_id"));
                  end;
               end loop;
            end if;
         end loop;
         Check (Length (Selected) > 0, "service programme task is not registered");
         Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
                "service admission requires an idle unexecuted task");
         F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
         Must ("read unexecuted service generation");
         Check (F.Records.Get (Task_Definition, "generation") = "0",
                "service admission cannot reset an execution generation");
      end Prerequisites;

      procedure Existing_Authority is
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read existing service admission authority");
         Check_Installation_Authority (Current);
         Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
                and then F.Records.Get (Current, "scalar.work.model") = Model,
                "service admission requires unchanged generic write denial and the qualified model");
         Check (Service_Profile_Definition = Definition,
                "service admission differs from the prequalified producer binding");
         for Cursor in Values.Iterate loop
            declare
               Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
               Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
            begin
               Check (not F.Records.Has (Current, Name)
                      or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                      "service audit service conflict: " & Name);
            end;
         end loop;
      end Existing_Authority;

      procedure Apply is
      begin
         if Changes.Is_Empty then return; end if;
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded service service");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded service service");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read prepared service service");
      end Apply;
   begin
      Check (Root = Ada.Directories.Current_Directory, "service preparation must run in its programme root");
      Check (Proof = Root & "/" & Service_Proof, "service proof must use its protected programme path");
      Check (Ada.Directories.Exists (Model), "qualified service audit model is absent");
      Validate (Ada.Command_Line.Argument (2));
      F.Stores.Open_To_Read (Native, Root, Status);
      Must ("open read-only service admission preflight");
      Prerequisites;
      F.Configurations.Read (Native, Current, Status);
      Must ("read service admission kind contract");
      Values.Include ("task_kind." & Service_Kind, F.Records.Get (Current, "task_kind.phase12_program"));
      Values.Include ("profile." & Service_Kind, Definition);
      Values.Include ("profile.phase12_service_owner_frozen", Owner_Definition);
      Values.Include ("scalar.task.profile." & Service_Kind, Service_Kind);
      Values.Include ("scalar.task.max_seconds." & Service_Kind, "1200");
      Values.Include ("map.model." & Service_Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      Values.Include ("set.task.gates." & Service_Kind, Programme_Gates);
      Values.Include ("scalar.task.isolation." & Service_Kind, "project");
      Values.Include ("map.permission.kind." & Service_Kind & ".write_source", "roots=" & Service_Document);
      Values.Include ("map.permission.kind." & Service_Kind & ".read_source",
                      "roots=" & Service_Document & "|" & Service_Proof);
      Values.Include ("map.permission.kind." & Service_Kind & ".run_tests", "profiles=" & Service_Kind);
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "write_specs", "run_build", "run_static_analysis", "execute_external_process",
          "create_children",
          "request_integration", "use_network"])
      loop
         Values.Include ("map.permission.kind." & Service_Kind & "." & Capability, "off");
      end loop;
      Existing_Authority;
      F.Stores.Close (Native);
      Checked := Phase12_Service.Verify (Proof);
      Check (Length (Checked.Revision) = 40, "qualified service owner revision is absent");
      declare
         Recovery : F.Stores.Recovery_Report;
         Evidence : Unbounded_String;
         Passed : Boolean;
      begin
         F.Stores.Open (Native, Root, Recovery, Status);
         Must ("open independently checked service owner context");
         Prerequisites;
         Existing_Authority;
         if not F.Records.Has (Current, "profile.phase12_service_owner_frozen") then
            Changes.Include ("profile.phase12_service_owner_frozen", Owner_Definition);
            if not F.Lines_Of (F.Records.Get (Current, "list.verification.full"))
              .Contains ("phase12_service_owner_frozen")
            then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Current, "list.verification.full")
                                & ASCII.LF & "phase12_service_owner_frozen");
            end if;
            Apply;
         end if;
         Change := F.Stores.No_Changes;
         F.Verification.Run_Profile (Native, Change, "phase12_service_owner_frozen", "", Evidence, Passed, Status);
         Must ("independently verify qualified service owner receipt");
         F.Stores.Commit (Native, Change, Status);
         Must ("retain independent service owner verification");
         Check (Passed, "qualified service owner verification failed: " & To_String (Evidence));
         F.Stores.Close (Native);
      end;
      Open_Project (Root, Ada.Command_Line.Argument (4));
      Register;
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "task_kind." & Service_Kind) then
         Changes.Include ("task_kind." & Service_Kind, Values ("task_kind." & Service_Kind));
         Apply;
      end if;
      if not F.Records.Has (Current, "profile." & Service_Kind) then
         Changes.Include ("profile." & Service_Kind, Definition);
      end if;
      if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Service_Kind) then
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Service_Kind);
      end if;
      Apply;
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
         begin
            if not F.Records.Has (Current, Name) then
               Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
            end if;
         end;
      end loop;
      Apply;
      Check_Service_Authority (Current);
      Service_Input (Fields);
      Fields.Include
        ("notes", "Read only the proof once. Create the missing audit directly with write_file. "
         & "Do not inspect source, binaries, earlier audits or directories. The missing audit is expected; "
         & "create it without trying to read it first. The proof and these instructions provide the audit facts. "
         & "Use the exact binding line below, then write the audit and finish with the final line status: complete. "
         & "Audit the qualified service deployment in " & Service_Document & ". Read "
         & Service_Proof & " directly. Begin with this exact standalone binding line: "
         & "TASK-12B-04 TASK-12B-03 INV-000025 15769/17288 SHA-256 UUID 202 "
         & "coordinator_identity_source=existing-store production_credit=false activation_authorized=false "
         & "runtime_scope=user system_manager_runtime_exercised=false. Include qualified owner revision "
         & To_String (Checked.Revision) & ", evidence manifest " & To_String (Checked.Manifest)
         & " and source fingerprint " & To_String (Checked.Source_Fingerprint) & ". "
         & "This is a read-only document audit. Explain doctor startup checks, exact evidence/tool SHA-256 "
         & "bindings, persistent UUIDs from existing stores, isolated filesystem install-only authority, "
         & "daemon and timer modes, retained PrivateTmp and hardening, explicit external helper bindings, "
         & "user account and group conditions, bounded restart and native rate limiting. Distinguish "
         & "simulated signing authority and unit fixtures from real owners and actual isolated user-manager "
         & "service start, verified process kill/recovery, five startup refusals, bounded native restart limit "
         & "and clean stop. All runtime checks use the exact delivered executable. The system-manager "
         & "runtime was not exercised; system modes have rendering checks only. The coordinator UUID comes "
         & "from existing state and is never derived from source hashes. Include 202 measured production "
         & "sources. Tests supply no production projects, remediation or scheduled-day credit. Write only "
         & "the audit and finish. Do not edit proof, source, tests, configuration or native state. Do not "
         & "start services, install, run manual verification, send notifications, change model settings or "
         & "request integration. The independent harness captures the actual document work and retains "
         & "all seven native completion gates.");
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
      Must ("bind service audit to independently qualified evidence");
      if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
         F.Tasks.Move (Native, Change, To_String (Selected), "accepted",
                       "qualified bounded service receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified service audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit service audit definition and acceptance together");
      Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded service audit is not natively ready");
      Check_Consistency;
      Ada.Text_IO.Put_Line ("service audit ready: " & To_String (Selected) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare_Service_Audit;

   procedure Prepare_Discovery_Audit is
      Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
      Proof : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
      Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
      Definition : constant String := Discovery_Profile_Definition;
      Owner_Definition : constant String := Discovery_Profile_Definition (Owner_Only => True);
      Checked : Phase12_Discovery.Binding;
      Current : F.Records.Item;
      Values, Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Fields : F.Tasks.Field_Map;
      Selected : Unbounded_String;

      procedure Prerequisites is
         Task_Definition : F.Records.Item;
         Seen : Sets.Set;
      begin
         Selected := Null_Unbounded_String;
         for Id of F.Tasks.List (Native) loop
            F.Tasks.Definition (Native, Id, Task_Definition, Status);
            Must ("read discovery prerequisite identity");
            if Task_Field (Task_Definition, "phase12_id") = Discovery_Id
              and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
            then
               Check (Length (Selected) = 0, "discovery task identity is ambiguous");
               Selected := To_Unbounded_String (Id);
               Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Discovery_Kind,
                      "discovery admission cannot replace an unrelated task kind");
               Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length = 1,
                      "discovery audit must retain the completed native B01 prerequisite");
               for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
                  Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                         "discovery audit waits for an incomplete native B01 audit");
                  declare
                     Definition : F.Records.Item;
                  begin
                     F.Tasks.Definition (Native, Dependency, Definition, Status);
                     Must ("read exact discovery prerequisite component");
                     Check (Task_Field (Definition, "phase12_id") = Config_Id
                            and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                            "discovery prerequisite is not the unique native B01 audit");
                     Check (Dependency = "TASK-020"
                            and then F.Records.Get (Definition, "kind") = Config_Kind
                            and then F.Tasks.Gate_Names (Native, Config_Kind).Length = 7,
                            "discovery prerequisite requires the exact seven-gate native B01 audit");
                     declare
                        Runtime, Invocation : F.Records.Item;
                     begin
                        F.Stores.Read (Native, F.Tasks_Area, Dependency & ".state", Runtime, Status);
                        Must ("read exact completed B01 generation");
                        F.Stores.Read (Native, F.Invocations_Area, "INV-000023", Invocation, Status);
                        Must ("read actual prerequisite model invocation");
                        Check (F.Records.Get (Runtime, "generation") = "1"
                               and then F.Records.Get (Runtime, "changed_files") = Config_Document
                               and then F.Records.Get (Invocation, "schema_id") = "model.invocation"
                               and then F.Records.Get (Invocation, "task") = Dependency
                               and then F.Records.Get (Invocation, "generation") = "1"
                               and then F.Records.Get (Invocation, "state") = "completed"
                               and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result"),
                               "discovery prerequisite differs from retained actual native B01 work");
                     end;
                     Seen.Insert (Task_Field (Definition, "phase12_id"));
                  end;
               end loop;
            end if;
         end loop;
         Check (Length (Selected) > 0, "discovery programme task is not registered");
         Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
                "discovery admission requires an idle unexecuted task");
         F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
         Must ("read unexecuted discovery generation");
         Check (F.Records.Get (Task_Definition, "generation") = "0",
                "discovery admission cannot reset an execution generation");
      end Prerequisites;

      procedure Existing_Authority is
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read existing discovery admission authority");
         Check_Config_Authority (Current);
         Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
                and then F.Records.Get (Current, "scalar.work.model") = Model,
                "discovery admission requires unchanged generic write denial and the qualified model");
         Check (Discovery_Profile_Definition = Definition,
                "discovery admission differs from the prequalified producer binding");
         for Cursor in Values.Iterate loop
            declare
               Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
               Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
            begin
               Check (not F.Records.Has (Current, Name)
                      or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                      "discovery audit discovery conflict: " & Name);
            end;
         end loop;
      end Existing_Authority;

      procedure Apply is
      begin
         if Changes.Is_Empty then return; end if;
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded discovery discovery");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded discovery discovery");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read prepared discovery discovery");
      end Apply;
   begin
      Check (Root = Ada.Directories.Current_Directory, "discovery preparation must run in its programme root");
      Check (Proof = Root & "/" & Discovery_Proof, "discovery proof must use its protected programme path");
      Check (Ada.Directories.Exists (Model), "qualified discovery audit model is absent");
      Validate (Ada.Command_Line.Argument (2));
      F.Stores.Open_To_Read (Native, Root, Status);
      Must ("open read-only discovery admission preflight");
      Prerequisites;
      F.Configurations.Read (Native, Current, Status);
      Must ("read discovery admission kind contract");
      Values.Include ("task_kind." & Discovery_Kind, F.Records.Get (Current, "task_kind.phase12_program"));
      Values.Include ("profile." & Discovery_Kind, Definition);
      Values.Include ("profile.phase12_discovery_owner_frozen", Owner_Definition);
      Values.Include ("scalar.task.profile." & Discovery_Kind, Discovery_Kind);
      Values.Include ("scalar.task.max_seconds." & Discovery_Kind, "1200");
      Values.Include ("map.model." & Discovery_Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      Values.Include ("set.task.gates." & Discovery_Kind, Programme_Gates);
      Values.Include ("scalar.task.isolation." & Discovery_Kind, "project");
      Values.Include ("map.permission.kind." & Discovery_Kind & ".write_source", "roots=" & Discovery_Document);
      Values.Include ("map.permission.kind." & Discovery_Kind & ".read_source",
                      "roots=" & Discovery_Document & "|" & Discovery_Proof);
      Values.Include ("map.permission.kind." & Discovery_Kind & ".run_tests", "profiles=" & Discovery_Kind);
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "write_specs", "run_build", "run_static_analysis", "execute_external_process",
          "create_children",
          "request_integration", "use_network"])
      loop
         Values.Include ("map.permission.kind." & Discovery_Kind & "." & Capability, "off");
      end loop;
      Existing_Authority;
      F.Stores.Close (Native);
      Checked := Phase12_Discovery.Verify (Proof);
      Check (Length (Checked.Revision) = 40, "qualified discovery owner revision is absent");
      declare
         Recovery : F.Stores.Recovery_Report;
         Evidence : Unbounded_String;
         Passed : Boolean;
      begin
         F.Stores.Open (Native, Root, Recovery, Status);
         Must ("open independently checked discovery owner context");
         Prerequisites;
         Existing_Authority;
         if not F.Records.Has (Current, "profile.phase12_discovery_owner_frozen") then
            Changes.Include ("profile.phase12_discovery_owner_frozen", Owner_Definition);
            if not F.Lines_Of (F.Records.Get (Current, "list.verification.full"))
              .Contains ("phase12_discovery_owner_frozen")
            then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Current, "list.verification.full")
                                & ASCII.LF & "phase12_discovery_owner_frozen");
            end if;
            Apply;
         end if;
         Change := F.Stores.No_Changes;
         F.Verification.Run_Profile (Native, Change, "phase12_discovery_owner_frozen", "", Evidence, Passed, Status);
         Must ("independently verify qualified discovery owner receipt");
         F.Stores.Commit (Native, Change, Status);
         Must ("retain independent discovery owner verification");
         Check (Passed, "qualified discovery owner verification failed: " & To_String (Evidence));
         F.Stores.Close (Native);
      end;
      Open_Project (Root, Ada.Command_Line.Argument (4));
      Register;
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "task_kind." & Discovery_Kind) then
         Changes.Include ("task_kind." & Discovery_Kind, Values ("task_kind." & Discovery_Kind));
         Apply;
      end if;
      if not F.Records.Has (Current, "profile." & Discovery_Kind) then
         Changes.Include ("profile." & Discovery_Kind, Definition);
      end if;
      if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Discovery_Kind) then
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Discovery_Kind);
      end if;
      Apply;
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
         begin
            if not F.Records.Has (Current, Name) then
               Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
            end if;
         end;
      end loop;
      Apply;
      Check_Discovery_Authority (Current);
      Discovery_Input (Fields);
      Fields.Include
        ("notes", "Read only the proof once. Create the missing audit directly with write_file. "
         & "Do not inspect source, binaries, earlier audits or directories. The missing audit is expected. "
         & "Use the exact binding line below, write the audit and finish with the final line status: complete. "
         & "Audit qualified authoritative discovery in " & Discovery_Document & ". Read " & Discovery_Proof
         & " once. Begin with this exact standalone binding line: TASK-12B-05 TASK-12B-01 INV-000023 "
         & "15903/17423 SHA-256 UUID 203 database_identity_source=existing-owner-store "
         & "production_credit=false activation_authorized=false discovery_read_only=true registry_owner=ada_quality. "
         & "Include qualified coordinator revision " & To_String (Checked.Revision) & ", evidence manifest "
         & To_String (Checked.Manifest) & " and source fingerprint " & To_String (Checked.Source_Fingerprint)
         & ". Include qualified discovery producer revision 378d5cddb2f54ac6447a6363e9d8e6d2520a4669 and manifest "
         & "ff4ea11dcd0b54b72cbc345bc31aff596c4149b9b0319385576a2c0b80ed160e. This is a read-only source audit. "
         & "Explain the explicit owner project discover --read-only contract without fallback or implicit "
         & "registration; the existing discovery engine and registry remain owned by Ada Quality. Coordinator "
         & "observations are ephemeral, not a duplicate registry. Explain full inventory page and row validation "
         & "before coordinator leases, reconciliation, queueing or persistence. Only matching registered enabled "
         & "unremoved projects are eligible; found and missing projects are not. Explain unique IDs and paths, "
         & "unsupported schema/status refusal, independently selected persistent owner database UUID before and "
         & "after discovery, unchanged final inventory, and no partial observations on failure. UUIDs come from "
         & "existing owner state, never from source hashes. Include 203 measured coordinator production sources "
         & "and literal coverage 15903/17423; distinguish simulated contract fixtures from actual qualified-owner "
         & "read-only discovery on isolated explicitly initialized state. Real-owner tests preserve registry "
         & "bytes and refuse missing registries without creation. Tests supply no production projects, "
         & "remediations or scheduled-day credit. Write only this audit document. Do not edit proof, source, "
         & "tests, configuration or native state. Do not register projects, run manual verification, deploy, "
         & "send notifications, change model settings or request integration. The independent harness captures "
         & "the real document change and retains all seven native completion gates.");
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
      Must ("bind discovery audit to independently qualified evidence");
      if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
         F.Tasks.Move (Native, Change, To_String (Selected), "accepted",
                       "qualified bounded discovery receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified discovery audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit discovery audit definition and acceptance together");
      Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded discovery audit is not natively ready");
      Check_Consistency;
      Ada.Text_IO.Put_Line ("discovery audit ready: " & To_String (Selected) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare_Discovery_Audit;

   procedure Prepare_Initialization_Audit is
      Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
      Proof : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
      Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
      Definition : constant String := Initialization_Profile_Definition;
      Owner_Definition : constant String := Initialization_Profile_Definition (Owner_Only => True);
      Checked : Phase12_Initialization.Binding;
      Current : F.Records.Item;
      Values, Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Fields : F.Tasks.Field_Map;
      Selected : Unbounded_String;

      procedure Prerequisites is
         Task_Definition : F.Records.Item;
         Seen : Sets.Set;
      begin
         Selected := Null_Unbounded_String;
         for Id of F.Tasks.List (Native) loop
            F.Tasks.Definition (Native, Id, Task_Definition, Status);
            Must ("read initialization prerequisite identity");
            if Task_Field (Task_Definition, "phase12_id") = Initialization_Id
              and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
            then
               Check (Length (Selected) = 0, "initialization task identity is ambiguous");
               Selected := To_Unbounded_String (Id);
               Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Initialization_Kind,
                      "initialization admission cannot replace an unrelated task kind");
               Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length = 1,
                      "initialization audit must retain the completed native B05 prerequisite");
               for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
                  Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                         "initialization audit waits for an incomplete native B05 audit");
                  declare
                     Definition : F.Records.Item;
                  begin
                     F.Tasks.Definition (Native, Dependency, Definition, Status);
                     Must ("read exact initialization prerequisite component");
                     Check (Task_Field (Definition, "phase12_id") = Discovery_Id
                            and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                            "initialization prerequisite is not the unique native B05 audit");
                     Check (Dependency = "TASK-024"
                            and then F.Records.Get (Definition, "kind") = Discovery_Kind
                            and then F.Tasks.Gate_Names (Native, Discovery_Kind).Length = 7,
                            "initialization prerequisite requires the exact seven-gate native B05 audit");
                     declare
                        Runtime, Invocation : F.Records.Item;
                     begin
                        F.Stores.Read (Native, F.Tasks_Area, Dependency & ".state", Runtime, Status);
                        Must ("read exact completed B05 generation");
                        F.Stores.Read (Native, F.Invocations_Area, "INV-000027", Invocation, Status);
                        Must ("read actual prerequisite model invocation");
                        Check (F.Records.Get (Runtime, "generation") = "1"
                               and then F.Records.Get (Runtime, "changed_files") = Discovery_Document
                               and then F.Records.Get (Invocation, "schema_id") = "model.invocation"
                               and then F.Records.Get (Invocation, "task") = Dependency
                               and then F.Records.Get (Invocation, "generation") = "1"
                               and then F.Records.Get (Invocation, "state") = "completed"
                               and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result"),
                               "initialization prerequisite differs from retained actual native B05 work");
                     end;
                     Seen.Insert (Task_Field (Definition, "phase12_id"));
                  end;
               end loop;
            end if;
         end loop;
         Check (Length (Selected) > 0, "initialization programme task is not registered");
         Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
                "initialization admission requires an idle unexecuted task");
         F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
         Must ("read unexecuted initialization generation");
         Check (F.Records.Get (Task_Definition, "generation") = "0",
                "initialization admission cannot reset an execution generation");
      end Prerequisites;

      procedure Existing_Authority is
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read existing initialization admission authority");
         Check_Config_Authority (Current);
         Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
                and then F.Records.Get (Current, "scalar.work.model") = Model,
                "initialization admission requires unchanged generic write denial and the qualified model");
         Check (Initialization_Profile_Definition = Definition,
                "initialization admission differs from the prequalified producer binding");
         for Cursor in Values.Iterate loop
            declare
               Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
               Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
            begin
               Check (not F.Records.Has (Current, Name)
                      or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                      "initialization audit initialization conflict: " & Name);
            end;
         end loop;
      end Existing_Authority;

      procedure Apply is
      begin
         if Changes.Is_Empty then return; end if;
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded initialization initialization");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded initialization initialization");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read prepared initialization initialization");
      end Apply;
   begin
      Check (Root = Ada.Directories.Current_Directory, "initialization preparation must run in its programme root");
      Check (Proof = Root & "/" & Initialization_Proof, "initialization proof must use its protected programme path");
      Check (Ada.Directories.Exists (Model), "qualified initialization audit model is absent");
      Validate (Ada.Command_Line.Argument (2));
      F.Stores.Open_To_Read (Native, Root, Status);
      Must ("open read-only initialization admission preflight");
      Prerequisites;
      F.Configurations.Read (Native, Current, Status);
      Must ("read initialization admission kind contract");
      Values.Include ("task_kind." & Initialization_Kind, F.Records.Get (Current, "task_kind.phase12_program"));
      Values.Include ("profile." & Initialization_Kind, Definition);
      Values.Include ("profile.phase12_initialization_owner_frozen", Owner_Definition);
      Values.Include ("scalar.task.profile." & Initialization_Kind, Initialization_Kind);
      Values.Include ("scalar.task.max_seconds." & Initialization_Kind, "1200");
      Values.Include ("map.model." & Initialization_Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      Values.Include ("set.task.gates." & Initialization_Kind, Programme_Gates);
      Values.Include ("scalar.task.isolation." & Initialization_Kind, "project");
      Values.Include ("map.permission.kind." & Initialization_Kind & ".write_source",
                      "roots=" & Initialization_Document);
      Values.Include ("map.permission.kind." & Initialization_Kind & ".read_source",
                      "roots=" & Initialization_Document & "|" & Initialization_Proof);
      Values.Include ("map.permission.kind." & Initialization_Kind & ".run_tests", "profiles=" & Initialization_Kind);
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "write_specs", "run_build", "run_static_analysis", "execute_external_process",
          "create_children",
          "request_integration", "use_network"])
      loop
         Values.Include ("map.permission.kind." & Initialization_Kind & "." & Capability, "off");
      end loop;
      Existing_Authority;
      F.Stores.Close (Native);
      Checked := Phase12_Initialization.Verify (Proof);
      Check (Length (Checked.Revision) = 40, "qualified initialization owner revision is absent");
      declare
         Recovery : F.Stores.Recovery_Report;
         Evidence : Unbounded_String;
         Passed : Boolean;
      begin
         F.Stores.Open (Native, Root, Recovery, Status);
         Must ("open independently checked initialization owner context");
         Prerequisites;
         Existing_Authority;
         if not F.Records.Has (Current, "profile.phase12_initialization_owner_frozen") then
            Changes.Include ("profile.phase12_initialization_owner_frozen", Owner_Definition);
            if not F.Lines_Of (F.Records.Get (Current, "list.verification.full"))
              .Contains ("phase12_initialization_owner_frozen")
            then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Current, "list.verification.full")
                                & ASCII.LF & "phase12_initialization_owner_frozen");
            end if;
            Apply;
         end if;
         Change := F.Stores.No_Changes;
         F.Verification.Run_Profile
           (Native, Change, "phase12_initialization_owner_frozen", "", Evidence, Passed, Status);
         Must ("independently verify qualified initialization owner receipt");
         F.Stores.Commit (Native, Change, Status);
         Must ("retain independent initialization owner verification");
         Check (Passed, "qualified initialization owner verification failed: " & To_String (Evidence));
         F.Stores.Close (Native);
      end;
      Open_Project (Root, Ada.Command_Line.Argument (4));
      Register;
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "task_kind." & Initialization_Kind) then
         Changes.Include ("task_kind." & Initialization_Kind, Values ("task_kind." & Initialization_Kind));
         Apply;
      end if;
      if not F.Records.Has (Current, "profile." & Initialization_Kind) then
         Changes.Include ("profile." & Initialization_Kind, Definition);
      end if;
      if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Initialization_Kind) then
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Initialization_Kind);
      end if;
      Apply;
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
         begin
            if not F.Records.Has (Current, Name) then
               Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
            end if;
         end;
      end loop;
      Apply;
      Check_Initialization_Authority (Current);
      Initialization_Input (Fields);
      Fields.Include
        ("notes", "Read only the proof once. Create the missing audit directly with write_file. "
         & "Do not inspect source, binaries, earlier audits or directories. Create the expected missing audit "
         & "without trying to read it first. Write only " & Initialization_Document & ". Read "
         & Initialization_Proof & " directly. Begin with this exact standalone binding line: "
         & "TASK-12B-06 TASK-12B-05 INV-000027 16541/18085 SHA-256 UUID 209 "
         & "production_credit=false activation_authorized=false native_state_only=true created_here=owner-sdk "
         & "no_source_scaffold=true native_identity_source=existing-owner-store "
         & "initialization_requires=independent-signed-grant. Include qualified owner revision "
         & To_String (Checked.Revision) & ", evidence manifest " & To_String (Checked.Manifest)
         & " and source fingerprint " & To_String (Checked.Source_Fingerprint) & ". Include SDK revision "
         & "5d6137576611350327a96837c9630f16f87ffe1b and SDK manifest "
         & "e44f9d6020f6f5dbb314f2e0204b64faec2a6fcc48f84f51a39a6b6126d4dd46. "
         & "Explain inspection first, preservation of existing native tasks and project sources, partial-state "
         & "refusal, exact reviewed templates, owner-created initialization state, signed exact-plan grants, "
         & "lease fencing, durable intent, cancellation and read-only reconciliation of the same operation. "
         & "Native project identity comes from the existing owner store. Explain that UUIDs and source digests "
         & "serve distinct roles. Distinguish real supported SDK/store, signature and recovery tests from "
         & "simulated operator authority and production operation. This is a read-only document audit; tests "
         & "supply no production project, remediation or scheduled-day credit. Do not start models, native tasks "
         & "or services. Do not edit proof, source, tests, configuration or native state, run manual verification, "
         & "send notifications or request integration. The independent harness captures the actual document work "
         & "and retains all seven native completion gates. After write_file succeeds, send a separate final answer "
         & "with these three fields, each on its own line: status: done; summary: one line on the audit; "
         & "changed_files: docs/phase12/native-initialization-audit.md. Use exactly one status field in that "
         & "final answer. Keep the final answer separate from the audit file contents.");
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
      Must ("bind initialization audit to independently qualified evidence");
      if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
         F.Tasks.Move (Native, Change, To_String (Selected), "accepted",
                       "qualified bounded initialization receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified initialization audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit initialization audit definition and acceptance together");
      Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded initialization audit is not natively ready");
      Check_Consistency;
      Ada.Text_IO.Put_Line ("initialization audit ready: " & To_String (Selected) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare_Initialization_Audit;

   procedure Prepare_Onboarding_Audit is
      Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
      Proof : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
      Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
      Definition : constant String := Onboarding_Profile_Definition;
      Owner_Definition : constant String := Onboarding_Profile_Definition (Owner_Only => True);
      Checked : Phase12_Onboarding.Binding;
      Current : F.Records.Item;
      Values, Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Fields : F.Tasks.Field_Map;
      Selected : Unbounded_String;

      procedure Prerequisites is
         Task_Definition : F.Records.Item;
         Seen : Sets.Set;
      begin
         Selected := Null_Unbounded_String;
         for Id of F.Tasks.List (Native) loop
            F.Tasks.Definition (Native, Id, Task_Definition, Status);
            Must ("read onboarding prerequisite identity");
            if Task_Field (Task_Definition, "phase12_id") = Onboarding_Id
              and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
            then
               Check (Length (Selected) = 0, "onboarding task identity is ambiguous");
               Selected := To_Unbounded_String (Id);
               Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Onboarding_Kind,
                      "onboarding admission cannot replace an unrelated task kind");
               Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length = 1,
                      "onboarding audit must retain the completed native B06 prerequisite");
               for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
                  Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                         "onboarding audit waits for an incomplete native B06 audit");
                  declare
                     Definition : F.Records.Item;
                  begin
                     F.Tasks.Definition (Native, Dependency, Definition, Status);
                     Must ("read exact onboarding prerequisite component");
                     Check (Task_Field (Definition, "phase12_id") = Initialization_Id
                            and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                            "onboarding prerequisite is not the unique native B06 audit");
                     Check (Dependency = "TASK-025"
                            and then F.Records.Get (Definition, "kind") = Initialization_Kind
                            and then F.Tasks.Gate_Names (Native, Initialization_Kind).Length = 7,
                            "onboarding prerequisite requires the exact seven-gate native B06 audit");
                     declare
                        Runtime, Invocation : F.Records.Item;
                     begin
                        F.Stores.Read (Native, F.Tasks_Area, Dependency & ".state", Runtime, Status);
                        Must ("read exact completed B06 generation");
                        F.Stores.Read (Native, F.Invocations_Area, "INV-000028", Invocation, Status);
                        Must ("read actual prerequisite model invocation");
                        Check (F.Records.Get (Runtime, "generation") = "1"
                               and then F.Records.Get (Runtime, "changed_files") = Initialization_Document
                               and then F.Records.Get (Invocation, "schema_id") = "model.invocation"
                               and then F.Records.Get (Invocation, "task") = Dependency
                               and then F.Records.Get (Invocation, "generation") = "1"
                               and then F.Records.Get (Invocation, "state") = "completed"
                               and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result"),
                               "onboarding prerequisite differs from retained actual native B06 work");
                     end;
                     Seen.Insert (Task_Field (Definition, "phase12_id"));
                  end;
               end loop;
            end if;
         end loop;
         Check (Length (Selected) > 0, "onboarding programme task is not registered");
         Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
                "onboarding admission requires an idle unexecuted task");
         F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
         Must ("read unexecuted onboarding generation");
         Check (F.Records.Get (Task_Definition, "generation") = "0",
                "onboarding admission cannot reset an execution generation");
      end Prerequisites;

      procedure Existing_Authority is
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read existing onboarding admission authority");
         Check_Config_Authority (Current);
         Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
                and then F.Records.Get (Current, "scalar.work.model") = Model,
                "onboarding admission requires unchanged generic write denial and the qualified model");
         Check (Onboarding_Profile_Definition = Definition,
                "onboarding admission differs from the prequalified producer binding");
         for Cursor in Values.Iterate loop
            declare
               Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
               Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
            begin
               Check (not F.Records.Has (Current, Name)
                      or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                      "onboarding audit configuration conflict: " & Name);
            end;
         end loop;
      end Existing_Authority;

      procedure Apply is
      begin
         if Changes.Is_Empty then return; end if;
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded onboarding configuration");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded onboarding configuration");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read prepared onboarding configuration");
      end Apply;
   begin
      Check (Root = Ada.Directories.Current_Directory, "onboarding preparation must run in its programme root");
      Check (Proof = Root & "/" & Onboarding_Proof, "onboarding proof must use its protected programme path");
      Check (Ada.Directories.Exists (Model), "qualified onboarding audit model is absent");
      Validate (Ada.Command_Line.Argument (2));
      F.Stores.Open_To_Read (Native, Root, Status);
      Must ("open read-only onboarding admission preflight");
      Prerequisites;
      F.Configurations.Read (Native, Current, Status);
      Must ("read onboarding admission kind contract");
      Values.Include ("task_kind." & Onboarding_Kind, F.Records.Get (Current, "task_kind.phase12_program"));
      Values.Include ("profile." & Onboarding_Kind, Definition);
      Values.Include ("profile.phase12_onboarding_owner_frozen", Owner_Definition);
      Values.Include ("scalar.task.profile." & Onboarding_Kind, Onboarding_Kind);
      Values.Include ("scalar.task.max_seconds." & Onboarding_Kind, "1200");
      Values.Include ("map.model." & Onboarding_Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      Values.Include ("set.task.gates." & Onboarding_Kind, Programme_Gates);
      Values.Include ("scalar.task.isolation." & Onboarding_Kind, "project");
      Values.Include ("map.permission.kind." & Onboarding_Kind & ".write_source",
                      "roots=" & Onboarding_Document);
      Values.Include ("map.permission.kind." & Onboarding_Kind & ".read_source",
                      "roots=" & Onboarding_Document & "|" & Onboarding_Proof);
      Values.Include ("map.permission.kind." & Onboarding_Kind & ".run_tests", "profiles=" & Onboarding_Kind);
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "write_specs", "run_build", "run_static_analysis", "execute_external_process",
          "create_children",
          "request_integration", "use_network"])
      loop
         Values.Include ("map.permission.kind." & Onboarding_Kind & "." & Capability, "off");
      end loop;
      Existing_Authority;
      F.Stores.Close (Native);
      Checked := Phase12_Onboarding.Verify (Proof);
      Check (Length (Checked.Revision) = 40, "qualified onboarding owner revision is absent");
      declare
         Recovery : F.Stores.Recovery_Report;
         Evidence : Unbounded_String;
         Passed : Boolean;
      begin
         F.Stores.Open (Native, Root, Recovery, Status);
         Must ("open independently checked onboarding owner context");
         Prerequisites;
         Existing_Authority;
         if not F.Records.Has (Current, "profile.phase12_onboarding_owner_frozen") then
            Changes.Include ("profile.phase12_onboarding_owner_frozen", Owner_Definition);
            if not F.Lines_Of (F.Records.Get (Current, "list.verification.full"))
              .Contains ("phase12_onboarding_owner_frozen")
            then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Current, "list.verification.full")
                                & ASCII.LF & "phase12_onboarding_owner_frozen");
            end if;
            Apply;
         end if;
         Change := F.Stores.No_Changes;
         F.Verification.Run_Profile
           (Native, Change, "phase12_onboarding_owner_frozen", "", Evidence, Passed, Status);
         Must ("independently verify qualified onboarding owner receipt");
         F.Stores.Commit (Native, Change, Status);
         Must ("retain independent onboarding owner verification");
         Check (Passed, "qualified onboarding owner verification failed: " & To_String (Evidence));
         F.Stores.Close (Native);
      end;
      Open_Project (Root, Ada.Command_Line.Argument (4));
      Register;
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "task_kind." & Onboarding_Kind) then
         Changes.Include ("task_kind." & Onboarding_Kind, Values ("task_kind." & Onboarding_Kind));
         Apply;
      end if;
      if not F.Records.Has (Current, "profile." & Onboarding_Kind) then
         Changes.Include ("profile." & Onboarding_Kind, Definition);
      end if;
      if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Onboarding_Kind) then
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Onboarding_Kind);
      end if;
      Apply;
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
         begin
            if not F.Records.Has (Current, Name) then
               Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
            end if;
         end;
      end loop;
      Apply;
      Check_Onboarding_Authority (Current);
      Onboarding_Input (Fields);
      Fields.Include
        ("notes", "Read only the proof once. Create the missing audit directly with write_file. "
         & "Do not inspect source, binaries, earlier audits or directories. Create the expected missing audit "
         & "without trying to read it first. Write only " & Onboarding_Document & ". Read "
         & Onboarding_Proof & " directly. Begin with this exact standalone binding line: "
         & "TASK-12B-07 TASK-12B-06 INV-000028 17043/18611 SHA-256 UUID 215 "
         & "production_credit=false activation_authorized=false configuration_only=true onboarding_default=observe "
         & "no_source_scaffold=true native_identity_source=existing-owner-store "
         & "policy_ceiling=global history=atomic-immutable. Include qualified owner revision "
         & To_String (Checked.Revision) & ", evidence manifest " & To_String (Checked.Manifest)
         & " and source fingerprint " & To_String (Checked.Source_Fingerprint) & ". Include SDK revision "
         & "5d6137576611350327a96837c9630f16f87ffe1b and SDK manifest "
         & "e44f9d6020f6f5dbb314f2e0204b64faec2a6fcc48f84f51a39a6b6126d4dd46. "
         & "Explain Observe by default, all four project modes and current global policy ceilings, permission "
         & "intersection, revision fencing, operation replay and registration preserving saved preferences. Explain "
         & "atomic current snapshot, immutable history and content publication, concurrent writer fencing, failed "
         & "publication rollback, restart and read-only recovery, and refusal of corrupt history. Project preferences "
         & "provide no production or task execution authority. Existing native tasks and sources remain preserved. "
         & "Native project identity comes from the existing owner store. Explain that UUIDs and source digests "
         & "serve distinct roles. Distinguish real supported SDK/store, concurrency and recovery tests from "
         & "simulated operator authority and production operation. This is a read-only document audit; tests "
         & "supply no production project, remediation or scheduled-day credit. Do not start models, native tasks "
         & "or services. Do not edit proof, source, tests, configuration or native state, run manual verification, "
         & "send notifications or request integration. The independent harness captures the actual document work "
         & "and retains all seven native completion gates. After write_file succeeds, send a separate final answer "
         & "with these three fields, each on its own line: status: done; summary: one line on the audit; "
         & "changed_files: docs/phase12/native-onboarding-audit.md. Use exactly one status field in that "
         & "final answer. Keep the final answer separate from the audit file contents.");
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
      Must ("bind onboarding audit to independently qualified evidence");
      if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
         F.Tasks.Move (Native, Change, To_String (Selected), "accepted",
                       "qualified bounded onboarding receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified onboarding audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit onboarding audit definition and acceptance together");
      Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded onboarding audit is not natively ready");
      Check_Consistency;
      Ada.Text_IO.Put_Line ("onboarding audit ready: " & To_String (Selected) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare_Onboarding_Audit;

   procedure Prepare_Snapshot_Audit is separate;
   package body Inventory_Audits is separate;

   procedure Prepare_Baseline_Audit is
      Root : constant String := Ada.Command_Line.Argument (3);
      Repair : constant Boolean := Ada.Command_Line.Argument (1) = "repair-component";
      Component : constant Boolean := Repair or else Ada.Command_Line.Argument (1) = "prepare-component";
      Programme_Id : constant String := (if Component then Ada.Command_Line.Argument (7) else "TASK-1200-03");
      Kind : constant String := (if Component then Component_Kind (Programme_Id) else Baseline_Kind);
      Audit : constant String :=
        (if Component then Component_Document (Programme_Id) else "docs/phase12/baseline-audit.md");
      Read_Proof : constant String :=
        (if Component then "docs/phase12/component-proof.json" else "docs/phase12/baseline.md");
      Profile : constant String :=
        (if Component then Kind else "phase12_baseline_frozen");
      Current : F.Records.Item;
      Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Fields : F.Tasks.Field_Map;
      Change : F.Stores.Transaction;
      Id : Unbounded_String;

      procedure Fixed (Name, Value : String) is
         Existing : constant String := F.Records.Get (Current, Name);
      begin
         Check (not F.Records.Has (Current, Name) or else Existing = Value
                or else (((Name'Length > 4 and then Name (Name'First .. Name'First + 3) = "set.")
                          or else (Name'Length > 10 and then Name (Name'First .. Name'First + 9) = "map.model."))
                         and then Canonical_Set (Existing) = Canonical_Set (Value)),
                "baseline audit configuration conflict: " & Name);
         if not F.Records.Has (Current, Name) then Changes.Include (Name, Value); end if;
      end Fixed;

      procedure Check_Repair (Store : F.Stores.Store) is
         Definition, Settings : F.Records.Item;
         Found : Boolean := False;
         Expected : constant String := Ada.Command_Line.Argument (8);
      begin
         Check (Expected'Length in 1 .. 9 and then (for all C of Expected => C in '0' .. '9'),
                "repair requires an exact numeric definition revision");
         for Task_Id of F.Tasks.List (Store) loop
            F.Tasks.Definition (Store, Task_Id, Definition, Status);
            Must ("read explicit audit repair identity");
            if Task_Field (Definition, "phase12_id") = Programme_Id
              and then F.Tasks.State_Of (Store, Task_Id) not in "rejected" | "cancelled"
            then
               Check (not Found, "explicit audit repair identity is ambiguous");
               Found := True;
               Check (F.Records.Revision (Definition) = Natural'Value (Expected),
                      "explicit audit repair definition revision changed");
               Check (F.Tasks.State_Of (Store, Task_Id) = "blocked"
                      and then Task_Field (Definition, "kind") = Kind
                      and then Task_Field (Definition, "title") /= Audit_Title (Programme_Id),
                      "explicit audit repair requires a blocked legacy component audit");
               Id := To_Unbounded_String (Task_Id);
            end if;
         end loop;
         Check (Found, "explicit audit repair task does not exist");
         F.Configurations.Read (Store, Settings, Status);
         Must ("read existing audit repair authority");
         Check_Component_Authority (Settings, Programme_Id);
      end Check_Repair;
   begin
      Validate (Ada.Command_Line.Argument (2));
      if Repair then
         --  Refuse stale or repeated operator requests before qualification or registration can write.
         F.Stores.Open_To_Read (Native, Root, Status);
         Must ("open explicit audit repair preflight");
         Check_Repair (Native);
         F.Stores.Close (Native);
      end if;
      --  Qualification must pass before any implementation-task authority is granted.
      Verify_Baseline (Root, Ada.Command_Line.Argument (5), Component);
      Open_Project (Root, Ada.Command_Line.Argument (4));
      if Repair then Check_Repair (Native); end if;
      Register;
      Check (F.Tasks.State_Of (Native, Task_Ids ("TASK-1200-01")) = "complete",
             "repository baseline must complete before its audit");
      Id := To_Unbounded_String (Task_Ids (Programme_Id));
      if Component then
         declare
            Definition : F.Records.Item;
         begin
            F.Tasks.Definition (Native, To_String (Id), Definition, Status);
            Must ("read component audit prerequisites");
            for Dependency of F.Lines_Of (F.Records.Get (Definition, "depends_on")) loop
               Check (F.Tasks.Counts_As (Native, F.Tasks.State_Of (Native, Dependency)) = "complete",
                      "component audit waits for incomplete prerequisite: " & Dependency);
            end loop;
         end;
      end if;
      if Component and then F.Tasks.State_Of (Native, To_String (Id)) = "candidate" then
         --  The registered programme kind grants no source writing. Accept only after producer qualification;
         --  the bounded audit kind is installed below before any model can perform this work.
         Check (F.Records.Get (F.Configurations.Required (Native),
                              "map.permission.kind.phase12_program.write_source") = "off",
                "unprepared programme tasks must not have source-writing authority");
         Change := F.Stores.No_Changes;
         F.Tasks.Move (Native, Change, To_String (Id), "accepted", "qualified component receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified component audit");
         F.Stores.Commit (Native, Change, Status);
         Must ("commit component audit acceptance");
      end if;
      if F.Tasks.State_Of (Native, To_String (Id)) = "cancelled" then
         declare
            Definition : F.Records.Item;
         begin
            F.Tasks.Definition (Native, To_String (Id), Definition, Status);
            Must ("read cancelled baseline audit");
            Check (F.Records.Get (Definition, "kind") = Kind,
                   "only the bounded baseline audit may be reopened for retry");
            Change := F.Stores.No_Changes;
            F.Tasks.Move (Native, Change, To_String (Id), "accepted", "retry cancelled bounded baseline audit",
                          Granted => [F.Transitions.Ordinary => True, F.Transitions.Reopen => True, others => False],
                          Status => Status, Actor => "user");
            Must ("reopen cancelled baseline audit");
            F.Stores.Commit (Native, Change, Status);
            Must ("commit baseline audit reopening");
         end;
      end if;
      Check (F.Tasks.State_Of (Native, To_String (Id)) in "accepted" | "blocked",
             "baseline audit must be idle and editable");
      if Component then
         Check (F.Tasks.State_Of (Native, To_String (Id)) = (if Repair then "blocked" else "accepted"),
                "component audit requires an accepted task with completed prerequisites");
      end if;
      F.Configurations.Read (Native, Current, Status);
      Must ("read baseline audit configuration");
      if not F.Records.Has (Current, "task_kind." & Kind) then
         --  The public change planner resolves permission levels against existing kinds.
         --  Introduce the unused kind first; no task receives it until its restrictions are committed.
         Changes.Include ("task_kind." & Kind, F.Records.Get (Current, "task_kind.phase12_program"));
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan baseline audit kind");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record unused baseline audit kind");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read baseline audit kind configuration");
      end if;
      if Component then
         declare
            Producers : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
            Definition : constant String := "receipts[timeout=600, keep=whole]: tools/bin/phase12_native "
              & "check-component-audit '" & Producers & "' docs/phase12/component-proof.json " & Programme_Id;
         begin
            Check (Definition = Component_Profile_Definition (Current, Programme_Id),
                   "component profile differs from its prequalified producer binding");
            Fixed ("profile." & Profile, Definition);
            if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Profile) then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Current, "list.verification.full") & ASCII.LF & Profile);
            end if;
            if not Changes.Is_Empty then
               --  Permission planning resolves profiles already in the store.
               --  Introduce this unused verifier before assigning test or write authority.
               F.Configurations.Plan_Change (Native, Changes, Planned, Status);
               Must ("plan unused component verification profile");
               F.Configurations.Reconfigure (Native, Planned, Revision, Status);
               Must ("record unused component verification profile");
               Changes.Clear;
               F.Configurations.Read (Native, Current, Status);
               Must ("read prepared component verification profile");
            end if;
         end;
      end if;
      Fixed ("task_kind." & Kind, F.Records.Get (Current, "task_kind.phase12_program"));
      Fixed ("scalar.task.profile." & Kind, Profile);
      Check (Ada.Directories.Exists (Ada.Command_Line.Argument (6)), "selected baseline audit model is absent");
      Fixed ("scalar.work.model", Ada.Directories.Full_Name (Ada.Command_Line.Argument (6)));
      Fixed ("scalar.task.max_seconds." & Kind, "1200");
      if Canonical_Set (F.Records.Get (Current, "map.model." & Kind))
        = Canonical_Set ("context=32768,reserve=12288,overhead=4096,tools=true")
      then
         --  The observed host cannot submit the larger GPU allocation. Keep the mandatory context
         --  and reserve conversation space instead of filling the window with optional source excerpts.
         Changes.Include ("map.model." & Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      else
         Fixed ("map.model." & Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
      end if;
      if not Component then Fixed ("scalar.work.profile", Baseline_Kind); end if;
      Fixed ("set.task.gates." & Kind, Programme_Gates);
      Fixed ("scalar.task.isolation." & Kind, "project");
      Fixed ("map.permission.kind." & Kind & ".write_source", "roots=" & Audit);
      if F.Records.Get (Current, "map.permission.kind." & Kind & ".read_source") = "roots=docs/phase12/" then
         Changes.Include ("map.permission.kind." & Kind & ".read_source",
                          "roots=" & Audit & "|" & Read_Proof);
      else
         Fixed ("map.permission.kind." & Kind & ".read_source",
                "roots=" & Audit & "|" & Read_Proof);
      end if;
      Fixed ("map.permission.kind." & Kind & ".write_specs", "off");
      Fixed ("map.permission.kind." & Kind & ".run_build", "off");
      Fixed ("map.permission.kind." & Kind & ".run_tests", "profiles=" & Profile);
      Fixed ("map.permission.kind." & Kind & ".run_static_analysis", "off");
      Fixed ("map.permission.kind." & Kind & ".execute_external_process", "off");
      Fixed ("map.permission.kind." & Kind & ".create_children", "off");
      Fixed ("map.permission.kind." & Kind & ".request_integration", "off");
      Fixed ("map.permission.kind." & Kind & ".use_network", "off");
      if not Changes.Is_Empty then
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded baseline audit authority");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded baseline audit authority");
      end if;
      if Component then
         F.Configurations.Read (Native, Current, Status);
         Must ("read bounded component audit authority");
         Check_Component_Authority (Current, Programme_Id);
      end if;
      Fields.Include ("kind", Kind);
      if Component then
         Audit_Input (Fields, Programme_Id);
         Fields.Include ("notes", "Record only the independently qualified receipts for " & Programme_Id
                         & " in " & Audit & ". This is an audit in the quality_manager workspace; "
                         & "the owners' implementations and qualification are already complete. "
                         & "Read docs/phase12/component-proof.json directly; identify "
                         & Programme_Id & " and the five exact producer "
                         & "full 40-character revisions. A short table, the proof's native verification reference "
                         & "and one limitations paragraph are sufficient. State that component qualification "
                         & "provides no real production project, remediation or scheduled-day credit. "
                         & "Write the audit document and finish. Do not implement or explore the owners' code, "
                         & "repeat their acceptance criteria or run manual checks. "
                         & "The harness checks the immutable proof, receipt inventory and current native producer "
                         & "reference after your document change. Do not edit proof, inventories, gates, source, "
                         & "tests, configuration or native state. No production activation is authorized.");
      else
         Fields.Include ("notes", "Author only docs/phase12/baseline-audit.md. Producer qualification is already "
                         & "complete; this task publishes its audit document. Read baseline.md within the granted "
                         & "read roots, copy its five-producer frozen snapshot table, and retain its qualification "
                         & "limitations. Include MR VER-000011, the default-Qwen4 boundary grader and exact replay, "
                         & "the retained-counter limitations, and no production activation. Write the audit document "
                         & "and finish. The harness independently verifies the frozen producer receipts afterwards; "
                         & "you need no other programme documents, source exploration or manual check execution. "
                         & "Do not edit the proof, inventory, gates, tests or native state.");
      end if;
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Id), Fields, Status);
      Must ("bind baseline task to bounded audit kind");
      if Repair then
         F.Tasks.Move (Native, Change, To_String (Id), "accepted", "repair qualified audit input definition",
                       Status => Status, Actor => "user");
         Must ("accept explicit repaired component audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit baseline task revision");
      if F.Tasks.State_Of (Native, To_String (Id)) = "blocked" then
         Change := F.Stores.No_Changes;
         F.Tasks.Move (Native, Change, To_String (Id), "accepted", "qualified baseline audit can resume",
                       Status => Status, Actor => "user");
         Must ("accept recovered baseline audit");
         F.Stores.Commit (Native, Change, Status);
         Must ("commit baseline audit acceptance");
      end if;
      if Component then
         Check (F.Tasks.Ready (Native, To_String (Id)).Ready,
                "bounded component audit is not ready after admission");
      end if;
      Check_Consistency;
      Ada.Text_IO.Put_Line ("baseline audit ready: " & To_String (Id) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare_Baseline_Audit;

   procedure Inspect_Producer (Project : String; Profile : String := Producer_Profile) is
      Root : constant String := Ada.Directories.Full_Name (Project);
      Recovery : F.Stores.Recovery_Report;
      Evidence : F.Records.Item;
   begin
      Check (Ada.Directories.Simple_Name (Root) = "model_runner" and then F.Git.Top_Level (Root) = Root,
             "only the model_runner repository root has a supported producer check contract");
      Check (F.Stores.Is_Initialized (Root), "producer native workflow is not initialized");
      Stable_Producer_Environment;
      F.Stores.Open (Native, Root, Recovery, Status);
      Must ("open producer native workflow");
      declare
         Id : constant String := F.Verification.Latest (Native, "", Profile);
         Applicability : constant F.Verification.Applicability_Report := F.Verification.Applicable (Native, Id);
      begin
         Check (Id /= "", "producer has no release verification record");
         F.Stores.Read (Native, F.Verification_Area, Id, Evidence, Status);
         Must ("read producer verification record");
         Ada.Text_IO.Put_Line (Id & " passed=" & F.Records.Get (Evidence, "passed")
                               & " applicability=" & F.Verification.Kind_Said (Applicability.Kind));
         Ada.Text_IO.Put_Line ("recorded files=" & F.Lines_Of (F.Records.Get (Evidence, "files")).Length'Image);
         Ada.Text_IO.Put_Line ("changed during checks=" & F.Records.Get (Evidence, "changed_during"));
         for Reason of Applicability.Reasons loop Ada.Text_IO.Put_Line (Reason); end loop;
         declare
            Source : constant F.Repository.Graph := F.Repository.Now (Native);
            Lines : Unbounded_String;
            Current_Lines, Prior_Lines : F.Name_Lists.Vector;
            package Sorting is new F.Name_Lists.Generic_Sorting;
            use type F.Name_Lists.Vector;

            procedure Add (Line : String) is
            begin
               if Length (Lines) > 0 then Append (Lines, ASCII.LF); end if;
               Append (Lines, Line);
            end Add;
         begin
            for Index in 1 .. F.Repository.File_Count (Source) loop
               declare
                  File : constant F.Repository.File_Entry := F.Repository.File_At (Source, Index);
                  use type F.Repository.File_Role;
               begin
                  if File.Role /= F.Repository.Documentation then
                     Add (To_String (File.Fingerprint) & ASCII.HT & To_String (File.Path));
                  end if;
               end;
            end loop;
            for Reason of F.Repository.Unread_Paths (Source) loop Add ("unread" & ASCII.HT & Reason); end loop;
            for Line of F.Repository.Binary_Files (Source) loop
               declare
                  Cut : constant Natural := Ada.Strings.Fixed.Index (Line, [1 => ASCII.HT]);
               begin
                  if Cut > Line'First then
                     Add ("bytes:" & Line (Cut + 1 .. Line'Last) & ASCII.HT & Line (Line'First .. Cut - 1));
                  end if;
               end;
            end loop;
            Current_Lines := F.Lines_Of (To_String (Lines));
            Prior_Lines := F.Lines_Of (F.Records.Get (Evidence, "files"));
            Ada.Text_IO.Put_Line ("stored snapshot=" & F.Records.Get (Evidence, "repository_revision")
                                  & " recorded-lines=" & F.Fingerprint (F.Records.Get (Evidence, "files"))
                                  & " current-lines=" & F.Fingerprint (To_String (Lines)));
            Ada.Text_IO.Put_Line ("current graph=" & F.Repository.Graph_Fingerprint (Source));
            Ada.Text_IO.Put_Line ("same line order=" & Boolean'Image (Current_Lines = Prior_Lines));
            declare
               Shown : Natural := 0;
            begin
               for Index in 1 .. Natural'Min (Natural (Current_Lines.Length), Natural (Prior_Lines.Length)) loop
                  if Current_Lines (Index) /= Prior_Lines (Index) then
                     Ada.Text_IO.Put_Line ("order difference" & Index'Image & " recorded=" & Prior_Lines (Index));
                     Ada.Text_IO.Put_Line ("order difference" & Index'Image & " current=" & Current_Lines (Index));
                     Shown := Shown + 1;
                     exit when Shown = 8;
                  end if;
               end loop;
            end;
            Sorting.Sort (Current_Lines);
            Sorting.Sort (Prior_Lines);
            Ada.Text_IO.Put_Line ("same sorted lines=" & Boolean'Image (Current_Lines = Prior_Lines));
         end;
         for Index in 1 .. F.Records.Field_Count (Evidence) loop
            declare
               Name : constant String := F.Records.Field_Name (Evidence, Index);
            begin
               if Name'Length > 6 and then Name (Name'First .. Name'First + 5) = "check." then
                  Ada.Text_IO.Put_Line (Name & "=" & F.Records.Get (Evidence, Name));
               end if;
            end;
         end loop;
      end;
      F.Stores.Close (Native);
   end Inspect_Producer;

   procedure Producer_Result (Project, Result_Id : String) is
      Root : constant String := Ada.Directories.Full_Name (Project);
      Recovery : F.Stores.Recovery_Report;
      Value : F.Results.Result;
   begin
      Check (Ada.Directories.Simple_Name (Root) = "model_runner" and then F.Git.Top_Level (Root) = Root,
             "only the model_runner repository root has a supported producer check contract");
      Check (F.Stores.Is_Initialized (Root), "producer native workflow is not initialized");
      F.Stores.Open (Native, Root, Recovery, Status);
      Must ("open producer native workflow");
      F.Results.Read (Native, Result_Id, Value, Status);
      Must ("read integrity-checked producer result");
      Check (Value.Retired = Null_Unbounded_String, "producer result payload has been retired");
      Ada.Text_IO.Put (To_String (Value.Payload));
      F.Stores.Close (Native);
   end Producer_Result;

   procedure Prepare_Producer (Project : String) is
      use type F.Name_Lists.Vector;
      Root : constant String := Ada.Directories.Full_Name (Project);
      Scratch : constant String := ".phase12-cli-full-current";
      Exclusions : constant F.Name_Lists.Vector := F.Lines_Of
        (Scratch & ASCII.LF & "config/model_runner_config.ads" & ASCII.LF
         & "config/model_runner_config.gpr" & ASCII.LF & "config/model_runner_config.h");
      Recovery : F.Stores.Recovery_Report;
      Settings : F.Records.Item;
      Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Skip : Unbounded_String;
   begin
      Check (Ada.Directories.Simple_Name (Root) = "model_runner" and then F.Git.Top_Level (Root) = Root,
             "only the model_runner repository root has a supported producer check contract");
      Check (F.Git.Status_Of (Root).Changes.Is_Empty, "producer source must remain clean");
      declare
         Repo : constant Version.Repository.Repository_Handle := Version.Repository.Open_Git_Dir
           (Version.Repository.Resolve_Git_Dir (Root));
      begin
         for Excluded of Exclusions loop
            Check (Version.Ignore.Is_Ignored
                     (Version.Ignore.Load (Repo), Excluded, Is_Directory => Excluded = Scratch),
                   "producer derived-input exclusion must already be ignored by Git");
            for Entry_Item of Version.Staging.Load (Repo) loop
               declare
                  Path : constant String := To_String (Entry_Item.Path);
               begin
                  Check (Path /= Excluded
                         and then not (Path'Length > Excluded'Length
                                       and then Path (Path'First .. Path'First + Excluded'Length) = Excluded & "/"),
                         "producer derived-input exclusion would omit a tracked input");
               end;
            end loop;
         end loop;
      end;
      Check (F.Stores.Is_Initialized (Root), "producer native workflow is not initialized");
      Stable_Producer_Environment;
      F.Stores.Open (Native, Root, Recovery, Status);
      Must ("open producer native workflow");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read producer verification configuration");
      declare
         Definition : constant String := F.Records.Get (Settings, "profile." & Producer_Profile);
      begin
         Check (Definition in "" | Producer_Definition | Legacy_Producer_Definition,
                "existing producer verification profile has a different contract");
         if Definition /= Producer_Definition then
            Changes.Include ("profile." & Producer_Profile, Producer_Definition);
            if Definition = "" then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Settings, "list.verification.full") & ASCII.LF & Producer_Profile);
            end if;
         end if;
      end;
      declare
         Roots : constant F.Repository.Roots := F.Repository.Roots_Of (Native);
      begin
         for Name of Roots.Skip loop
            if Length (Skip) > 0 then Append (Skip, ASCII.LF); end if;
            Append (Skip, Name);
         end loop;
         for Excluded of Exclusions loop
            if not Roots.Skip.Contains (Excluded) then Append (Skip, ASCII.LF & Excluded); end if;
         end loop;
         if F.Lines_Of (To_String (Skip)) /= Roots.Skip then
            Changes.Include ("set.repository.skip", To_String (Skip));
         end if;
      end;
      if not Changes.Is_Empty then
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan complete producer verification context");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record complete producer verification context");
      end if;
      declare
         Source : constant F.Repository.Graph := F.Repository.Now (Native);
      begin
         Check (F.Repository.Unread_Count (Source) = 0,
                "producer snapshot still has unread inputs: "
                & (if F.Repository.Unread_Count (Source) = 0 then ""
                   else F.Repository.Unread_At (Source, 1)));
         for Index in 1 .. F.Repository.File_Count (Source) loop
            Check (not Exclusions.Contains (To_String (F.Repository.File_At (Source, Index).Path)),
                   "producer snapshot still includes a declared derived input");
         end loop;
         Ada.Text_IO.Put_Line ("producer snapshot complete: " & F.Repository.File_Count (Source)'Image & " files");
      end;
      F.Stores.Close (Native);
   end Prepare_Producer;

   function Is_Proof_Audit
     (Safety, Config_Audit, Deployment_Audit, Installation_Audit,
      Service_Audit, Discovery_Audit, Initialization_Audit, Onboarding_Audit, Snapshot_Audit : Boolean)
      return Boolean is
     (Safety or else Config_Audit or else Deployment_Audit or else Installation_Audit
      or else Service_Audit or else Discovery_Audit or else Initialization_Audit or else Onboarding_Audit
      or else Snapshot_Audit);

   function Proof_Kind
     (Config_Audit, Deployment_Audit, Installation_Audit,
      Service_Audit, Discovery_Audit, Initialization_Audit, Onboarding_Audit, Snapshot_Audit : Boolean)
      return String is
     (if Snapshot_Audit then Snapshot_Kind
      elsif Onboarding_Audit then Onboarding_Kind elsif Initialization_Audit then Initialization_Kind
      elsif Discovery_Audit then Discovery_Kind
      elsif Service_Audit then Service_Kind
      elsif Installation_Audit then Installation_Kind
      elsif Deployment_Audit then Deployment_Kind
      elsif Config_Audit then Config_Kind else Safety_Kind);

   function Proof_Document
     (Config_Audit, Deployment_Audit, Installation_Audit,
      Service_Audit, Discovery_Audit, Initialization_Audit, Onboarding_Audit, Snapshot_Audit : Boolean)
      return String is
     (if Snapshot_Audit then Snapshot_Document
      elsif Onboarding_Audit then Onboarding_Document elsif Initialization_Audit then Initialization_Document
      elsif Discovery_Audit then Discovery_Document
      elsif Service_Audit then Service_Document
      elsif Installation_Audit then Installation_Document
      elsif Deployment_Audit then Deployment_Document
      elsif Config_Audit then Config_Document else Safety_Document);

   function Allowed_Verification_Id
     (Id : String; Component, Safety, Config_Audit, Deployment_Audit, Installation_Audit,
      Service_Audit, Discovery_Audit, Initialization_Audit, Onboarding_Audit, Snapshot_Audit : Boolean)
      return Boolean is
     (Id in "TASK-1200-01" | "TASK-1200-02" | "TASK-1200-03" or else Component
      or else (Safety and then Id = Safety_Id) or else (Config_Audit and then Id = Config_Id)
      or else (Deployment_Audit and then Id = Deployment_Id)
      or else (Installation_Audit and then Id = Installation_Id)
      or else (Service_Audit and then Id = Service_Id)
      or else (Discovery_Audit and then Id = Discovery_Id)
      or else (Initialization_Audit and then Id = Initialization_Id)
      or else (Onboarding_Audit and then Id = Onboarding_Id)
      or else (Snapshot_Audit and then Id = Snapshot_Id));

   procedure Verify
     (Id : String; Safety : Boolean := False; Config_Audit : Boolean := False;
      Deployment_Audit : Boolean := False; Installation_Audit : Boolean := False;
      Service_Audit : Boolean := False; Discovery_Audit : Boolean := False; Initialization_Audit : Boolean := False;
      Onboarding_Audit : Boolean := False; Snapshot_Audit : Boolean := False;
      Inventory_Check : Boolean := False; K : Review := Backup_Review) is
      Change : F.Stores.Transaction;
      Evidence : Unbounded_String;
      Passed : Boolean;
      Native_Id : constant String := Task_Ids (Id);
      Component : constant Boolean := Is_Component_Id (Id);
      Proof_Audit : constant Boolean :=
        Inventory_Check or else Is_Proof_Audit
          (Safety, Config_Audit, Deployment_Audit, Installation_Audit,
      Service_Audit, Discovery_Audit, Initialization_Audit, Onboarding_Audit, Snapshot_Audit);
      Audit_Work : constant Boolean := Id = "TASK-1200-03" or else Component or else Proof_Audit;
      Kind : constant String :=
        (if Inventory_Check then Inventory_Audits.Kind (K)
         elsif Proof_Audit then
           Proof_Kind (Config_Audit, Deployment_Audit, Installation_Audit,
      Service_Audit, Discovery_Audit, Initialization_Audit, Onboarding_Audit, Snapshot_Audit)
         elsif Component then Component_Kind (Id) else Baseline_Kind);
      Audit : constant String :=
        (if Inventory_Check then Inventory_Audits.Audit (K)
         elsif Proof_Audit then
           Proof_Document (Config_Audit, Deployment_Audit, Installation_Audit,
      Service_Audit, Discovery_Audit, Initialization_Audit, Onboarding_Audit, Snapshot_Audit)
         elsif Component then Component_Document (Id) else "docs/phase12/baseline-audit.md");
      Profile : constant String :=
        (if Component or else Proof_Audit then Kind
         elsif Audit_Work then "phase12_baseline_frozen" else "catalog");
   begin
      Check ((Inventory_Check and then Id = Inventory_Audits.Id (K)) or else Allowed_Verification_Id
               (Id, Component, Safety, Config_Audit, Deployment_Audit, Installation_Audit,
                Service_Audit, Discovery_Audit, Initialization_Audit, Onboarding_Audit, Snapshot_Audit),
             "registration verification cannot certify other implementation tasks");
      if Audit_Work then
         declare
            Definition, Runtime, Settings : F.Records.Item;
         begin
            F.Tasks.Definition (Native, Native_Id, Definition, Status);
            Must ("read captured baseline audit definition");
            F.Stores.Read (Native, F.Tasks_Area, Native_Id & ".state", Runtime, Status);
            Must ("read captured baseline audit work");
            F.Configurations.Read (Native, Settings, Status);
            Must ("read baseline audit verification binding");
            if Component then
               Check (F.Records.Get (Definition, "kind") = Kind,
                      "component completion requires a bounded audit task");
               Check_Component_Authority (Settings, Id);
            end if;
            if Safety then Check_Safety_Authority (Settings); end if;
            if Config_Audit then Check_Captured_Config_Work; end if;
            if Deployment_Audit then Check_Captured_Deployment_Work; end if;
            if Installation_Audit then Check_Captured_Installation_Work; end if;
            if Service_Audit then Check_Captured_Service_Work; end if;
            if Discovery_Audit then Check_Captured_Discovery_Work; end if;
            if Initialization_Audit then Check_Captured_Initialization_Work; end if;
            if Onboarding_Audit then Check_Captured_Onboarding_Work; end if;
            if Inventory_Check then Inventory_Audits.Captured (K); end if;
            if Snapshot_Audit then Check_Captured_Snapshot_Work; end if;
            Check (F.Records.Get (Definition, "kind") = Kind
                   and then F.Records.Get (Settings, "scalar.task.profile." & Kind) = Profile
                   and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Kind))
                     = Canonical_Set (Programme_Gates), "baseline audit verification must retain its seven gates");
            Check (F.Lines_Of (F.Records.Get (Runtime, "changed_files")).Length = 1
                   and then F.Lines_Of (F.Records.Get (Runtime, "changed_files"))
                     .Contains (Audit)
                   and then Ada.Directories.Exists (Audit),
                   "baseline completion requires the real audit change captured by the native work harness");
         end;
         if F.Tasks.State_Of (Native, Native_Id) in "failed" | "blocked" then
            Change := F.Stores.No_Changes;
            F.Tasks.Move (Native, Change, Native_Id, "accepted", "recheck the retained native audit work",
                          Status => Status);
            Must ("resume retained baseline audit verification");
            F.Stores.Commit (Native, Change, Status);
            Must ("commit baseline audit verification resumption");
         end if;
      end if;
      Start_Task (Id);
      if Audit_Work and then F.Tasks.State_Of (Native, Native_Id) = "running" then
         Change := F.Stores.No_Changes;
         F.Tasks.Move (Native, Change, Native_Id, "verification", "recheck the captured audit artifact",
                       Status => Status);
         Must ("enter captured-work verification");
         F.Stores.Commit (Native, Change, Status);
         Must ("commit captured-work verification intent");
      end if;
      Change := F.Stores.No_Changes;
      F.Verification.Run_Profile (Native, Change, Profile, Native_Id, Evidence, Passed, Status);
      Must ("run native verification");
      F.Stores.Commit (Native, Change, Status);
      Must ("commit verification evidence");
      if not Passed and then Audit_Work
        and then F.Tasks.State_Of (Native, Native_Id) = "verification"
      then
         Change := F.Stores.No_Changes;
         F.Tasks.Move (Native, Change, Native_Id, "failed", "baseline recheck failed: " & To_String (Evidence),
                       Status => Status);
         Must ("retain failed baseline recheck state");
         F.Stores.Commit (Native, Change, Status);
         Must ("commit failed baseline recheck state");
      end if;
      Check (Passed, "native programme verification failed: " & To_String (Evidence));
      if F.Tasks.State_Of (Native, Native_Id) = "running" then
         Change := F.Stores.No_Changes;
         F.Tasks.Move (Native, Change, Native_Id, "verification", "independent check passed", Status => Status);
         Must ("enter verification");
         F.Stores.Commit (Native, Change, Status);
         Must ("commit verification state");
      end if;
      if F.Tasks.State_Of (Native, Native_Id) /= "complete" then
         Change := F.Stores.No_Changes;
         F.Verification.Complete_Task (Native, Change, Native_Id, Status);
         Must ("complete through native gates");
         F.Stores.Commit (Native, Change, Status);
         Must ("commit completion");
      end if;
      Ada.Text_IO.Put_Line (Id & " " & Native_Id & " " & To_String (Evidence));
   end Verify;
   function Run_Installation_Command return Boolean is
   begin
      if Ada.Command_Line.Argument_Count = 6
        and then Ada.Command_Line.Argument (1) = "prepare-installation"
      then
         Prepare_Installation_Audit;
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "verify-installation"
      then
         Validate (Ada.Command_Line.Argument (2));
         F.Stores.Open_To_Read (Native, Ada.Command_Line.Argument (3), Status);
         Must ("open read-only captured installation preflight");
         Check_Captured_Installation_Work;
         F.Stores.Close (Native);
         Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
         Register;
         Check_Consistency;
         Verify (Installation_Id, Installation_Audit => True);
         F.Stores.Close (Native);
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) in "check-installation-owner" | "check-installation-audit"
      then
         if Ada.Command_Line.Argument (1) = "check-installation-owner" then
            declare
               Checked : constant Phase12_Installation.Binding :=
                 Phase12_Installation.Verify (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            begin
               Ada.Text_IO.Put_Line ("qualified installation owner checked: " & To_String (Checked.Revision));
            end;
         else
            Phase12_Installation.Verify_Audit (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            Ada.Text_IO.Put_Line ("qualified installation audit independently checked; no production credit");
         end if;
      else
         return False;
      end if;
      return True;
   end Run_Installation_Command;

   function Run_Service_Command return Boolean is
   begin
      if Ada.Command_Line.Argument_Count = 6
        and then Ada.Command_Line.Argument (1) = "prepare-service"
      then
         Prepare_Service_Audit;
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "verify-service"
      then
         Validate (Ada.Command_Line.Argument (2));
         F.Stores.Open_To_Read (Native, Ada.Command_Line.Argument (3), Status);
         Must ("open read-only captured service preflight");
         Check_Captured_Service_Work;
         F.Stores.Close (Native);
         Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
         Register;
         Check_Consistency;
         Verify (Service_Id, Service_Audit => True);
         F.Stores.Close (Native);
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) in "check-service-owner" | "check-service-audit"
      then
         if Ada.Command_Line.Argument (1) = "check-service-owner" then
            declare
               Checked : constant Phase12_Service.Binding :=
                 Phase12_Service.Verify (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            begin
               Ada.Text_IO.Put_Line ("qualified service owner checked: " & To_String (Checked.Revision));
            end;
         else
            Phase12_Service.Verify_Audit (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            Ada.Text_IO.Put_Line ("qualified service audit independently checked; no production credit");
         end if;
      else
         return False;
      end if;
      return True;
   end Run_Service_Command;

   function Run_Discovery_Command return Boolean is
   begin
      if Ada.Command_Line.Argument_Count = 6
        and then Ada.Command_Line.Argument (1) = "prepare-discovery"
      then
         Prepare_Discovery_Audit;
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "verify-discovery"
      then
         Validate (Ada.Command_Line.Argument (2));
         F.Stores.Open_To_Read (Native, Ada.Command_Line.Argument (3), Status);
         Must ("open read-only captured discovery preflight");
         Check_Captured_Discovery_Work;
         F.Stores.Close (Native);
         Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
         Register;
         Check_Consistency;
         Verify (Discovery_Id, Discovery_Audit => True);
         F.Stores.Close (Native);
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) in "check-discovery-owner" | "check-discovery-audit"
      then
         if Ada.Command_Line.Argument (1) = "check-discovery-owner" then
            declare
               Checked : constant Phase12_Discovery.Binding :=
                 Phase12_Discovery.Verify (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            begin
               Ada.Text_IO.Put_Line ("qualified discovery owner checked: " & To_String (Checked.Revision));
            end;
         else
            Phase12_Discovery.Verify_Audit (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            Ada.Text_IO.Put_Line ("qualified discovery audit independently checked; no production credit");
         end if;
      else
         return False;
      end if;
      return True;
   end Run_Discovery_Command;

   function Run_Initialization_Command return Boolean is
   begin
      if Ada.Command_Line.Argument_Count = 6
        and then Ada.Command_Line.Argument (1) = "prepare-initialization"
      then
         Prepare_Initialization_Audit;
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "verify-initialization"
      then
         Validate (Ada.Command_Line.Argument (2));
         F.Stores.Open_To_Read (Native, Ada.Command_Line.Argument (3), Status);
         Must ("open read-only captured initialization preflight");
         Check_Captured_Initialization_Work;
         F.Stores.Close (Native);
         Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
         Register;
         Check_Consistency;
         Verify (Initialization_Id, Initialization_Audit => True);
         F.Stores.Close (Native);
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) in "check-initialization-owner" | "check-initialization-audit"
      then
         if Ada.Command_Line.Argument (1) = "check-initialization-owner" then
            declare
               Checked : constant Phase12_Initialization.Binding :=
                 Phase12_Initialization.Verify (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            begin
               Ada.Text_IO.Put_Line ("qualified initialization owner checked: " & To_String (Checked.Revision));
            end;
         else
            Phase12_Initialization.Verify_Audit (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            Ada.Text_IO.Put_Line ("qualified initialization audit independently checked; no production credit");
         end if;
      else
         return False;
      end if;
      return True;
   end Run_Initialization_Command;

   function Run_Onboarding_Command return Boolean is
   begin
      if Ada.Command_Line.Argument_Count = 6
        and then Ada.Command_Line.Argument (1) = "prepare-onboarding"
      then
         Prepare_Onboarding_Audit;
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "verify-onboarding"
      then
         Validate (Ada.Command_Line.Argument (2));
         F.Stores.Open_To_Read (Native, Ada.Command_Line.Argument (3), Status);
         Must ("open read-only captured onboarding preflight");
         Check_Captured_Onboarding_Work;
         F.Stores.Close (Native);
         Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
         Register;
         Check_Consistency;
         Verify (Onboarding_Id, Onboarding_Audit => True);
         F.Stores.Close (Native);
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) in "check-onboarding-owner" | "check-onboarding-audit"
      then
         if Ada.Command_Line.Argument (1) = "check-onboarding-owner" then
            declare
               Checked : constant Phase12_Onboarding.Binding :=
                 Phase12_Onboarding.Verify (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            begin
               Ada.Text_IO.Put_Line ("qualified onboarding owner checked: " & To_String (Checked.Revision));
            end;
         else
            Phase12_Onboarding.Verify_Audit (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            Ada.Text_IO.Put_Line ("qualified onboarding audit independently checked; no production credit");
         end if;
      else
         return False;
      end if;
      return True;
   end Run_Onboarding_Command;

   function Run_Inventory_Command return Boolean is
      package A renames Inventory_Audits;
      use Ada.Command_Line;
   begin
      if Argument_Count = 0 then return False; end if;
      for K in Review loop
         if Argument_Count = 6 and then Argument (1) = "prepare-" & A.Label (K) then
            A.Prepare (K);
            return True;
         elsif Argument_Count = 4 and then Argument (1) = "verify-" & A.Label (K) then
            Validate (Argument (2));
            F.Stores.Open_To_Read (Native, Argument (3), Status);
            Must ("open captured inventory preflight");
            A.Captured (K);
            F.Stores.Close (Native);
            Open_Project (Argument (3), Argument (4));
            Register;
            Check_Consistency;
            Verify (A.Id (K), Inventory_Check => True, K => K);
            F.Stores.Close (Native);
            return True;
         elsif Argument_Count = 3 and then
           Argument (1) in "check-" & A.Label (K) & "-owner" | "check-" & A.Label (K) & "-audit"
         then
            A.Evidence (K, Argument (2), Argument (3), Argument (1) = "check-" & A.Label (K) & "-audit");
            Ada.Text_IO.Put_Line (A.Label (K) & " inventory checked, no production credit");
            return True;
         end if;
      end loop;
      return False;
   end Run_Inventory_Command;

   function Run_Snapshot_Command return Boolean is
   begin
      if Ada.Command_Line.Argument_Count = 6
        and then Ada.Command_Line.Argument (1) = "prepare-snapshot"
      then
         Prepare_Snapshot_Audit;
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "verify-snapshot"
      then
         Validate (Ada.Command_Line.Argument (2));
         F.Stores.Open_To_Read (Native, Ada.Command_Line.Argument (3), Status);
         Must ("open read-only captured snapshot preflight");
         Check_Captured_Snapshot_Work;
         F.Stores.Close (Native);
         Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
         Register;
         Check_Consistency;
         Verify (Snapshot_Id, Snapshot_Audit => True);
         F.Stores.Close (Native);
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) in "check-snapshot-owner" | "check-snapshot-audit"
      then
         if Ada.Command_Line.Argument (1) = "check-snapshot-owner" then
            declare
               Checked : constant Phase12_Snapshot.Binding :=
                 Phase12_Snapshot.Verify (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            begin
               Ada.Text_IO.Put_Line ("qualified snapshot owner checked: " & To_String (Checked.Revision));
            end;
         else
            Phase12_Snapshot.Verify_Audit (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            Ada.Text_IO.Put_Line ("qualified snapshot audit independently checked; no production credit");
         end if;
      else
         return False;
      end if;
      return True;
   end Run_Snapshot_Command;

   procedure Run_Receipt_Command (Handled : out Boolean) is
   begin
      Handled := True;
      if Ada.Command_Line.Argument_Count = 7
        and then Ada.Command_Line.Argument (1) = "prepare-component"
      then
         Prepare_Baseline_Audit;
      elsif Ada.Command_Line.Argument_Count = 6
        and then Ada.Command_Line.Argument (1) = "prepare-config"
      then
         Prepare_Config_Audit;
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "verify-config"
      then
         Validate (Ada.Command_Line.Argument (2));
         F.Stores.Open_To_Read (Native, Ada.Command_Line.Argument (3), Status);
         Must ("open read-only captured configuration preflight");
         Check_Captured_Config_Work;
         F.Stores.Close (Native);
         Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
         Register;
         Check_Consistency;
         Verify (Config_Id, Config_Audit => True);
         F.Stores.Close (Native);
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) in "check-config-owner" | "check-config-audit"
      then
         if Ada.Command_Line.Argument (1) = "check-config-owner" then
            declare
               Checked : constant Phase12_Config.Binding :=
                 Phase12_Config.Verify (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            begin
               Ada.Text_IO.Put_Line ("qualified configuration owner checked: " & To_String (Checked.Revision));
            end;
         else
            Phase12_Config.Verify_Audit (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            Ada.Text_IO.Put_Line ("qualified configuration audit independently checked; no production credit");
         end if;
      elsif Ada.Command_Line.Argument_Count = 6
        and then Ada.Command_Line.Argument (1) = "prepare-deployment"
      then
         Prepare_Deployment_Audit;
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "verify-deployment"
      then
         Validate (Ada.Command_Line.Argument (2));
         F.Stores.Open_To_Read (Native, Ada.Command_Line.Argument (3), Status);
         Must ("open read-only captured deployment preflight");
         Check_Captured_Deployment_Work;
         F.Stores.Close (Native);
         Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
         Register;
         Check_Consistency;
         Verify (Deployment_Id, Deployment_Audit => True);
         F.Stores.Close (Native);
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) in "check-deployment-owner" | "check-deployment-audit"
      then
         if Ada.Command_Line.Argument (1) = "check-deployment-owner" then
            declare
               Checked : constant Phase12_Deployment.Binding :=
                 Phase12_Deployment.Verify (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            begin
               Ada.Text_IO.Put_Line ("qualified deployment owner checked: " & To_String (Checked.Revision));
            end;
         else
            Phase12_Deployment.Verify_Audit (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
            Ada.Text_IO.Put_Line ("qualified deployment audit independently checked; no production credit");
         end if;
      elsif Run_Inventory_Command or else Run_Snapshot_Command or else Run_Onboarding_Command then
         null;
      elsif Run_Initialization_Command then
         null;
      elsif Run_Discovery_Command then
         null;
      elsif Run_Service_Command then
         null;
      elsif Run_Installation_Command then
         null;
      elsif Ada.Command_Line.Argument_Count = 6
        and then Ada.Command_Line.Argument (1) = "prepare-safety"
      then
         Prepare_Safety_Audit;
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "verify-safety"
      then
         Validate (Ada.Command_Line.Argument (2));
         Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
         Register;
         Check_Consistency;
         Verify (Safety_Id, Safety => True);
         F.Stores.Close (Native);
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "check-safety-audit"
      then
         Check_Safety_Audit
           (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "check-safety-index"
      then
         Check_Baseline_Bindings (Ada.Command_Line.Argument (4), Ada.Command_Line.Argument (3));
         Phase12_Safety.Verify
           (Ada.Command_Line.Argument (2), Phase12_Baseline.Parse (Read_Text (Ada.Command_Line.Argument (3))),
            Ada.Command_Line.Argument (4));
         Ada.Text_IO.Put_Line ("safety evidence verified; native programme completion remains a separate gate");
      elsif Ada.Command_Line.Argument_Count = 8
        and then Ada.Command_Line.Argument (1) = "repair-component"
      then
         Prepare_Baseline_Audit;
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) = "verify-components"
      then
         Verify_Baseline (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3), Component => True);
      elsif Ada.Command_Line.Argument_Count = 4
        and then Ada.Command_Line.Argument (1) = "check-component-audit"
      then
         Check_Component_Audit
           (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) = "check-component-evidence"
      then
         Check_Baseline_Evidence (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3), Component => True);
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) = "verify-baseline"
      then
         Verify_Baseline (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
      elsif Ada.Command_Line.Argument_Count = 3
        and then Ada.Command_Line.Argument (1) = "check-baseline-evidence"
      then
         Check_Baseline_Evidence (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
      else
         Handled := False;
      end if;
   end Run_Receipt_Command;
begin
   Run_Receipt_Command (Receipt_Command_Handled);
   if Receipt_Command_Handled then return; end if;
   if Ada.Command_Line.Argument_Count = 6 and then Ada.Command_Line.Argument (1) = "prepare-baseline" then
      Prepare_Baseline_Audit;
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 4 and then Ada.Command_Line.Argument (1) = "check-coverage-format" then
      declare
         Counts : constant Phase12_Baseline.Coverage_Counts := Phase12_Baseline.Read_Coverage
           (Read_Text (Ada.Command_Line.Argument (2)), Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
      begin
         Ada.Text_IO.Put_Line ("coverage envelope valid:" & Counts.Covered'Image & "/" & Counts.Total'Image);
         Ada.Text_IO.Put_Line ("producer qualification has not been verified");
      end;
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 3 and then Ada.Command_Line.Argument (1) = "check-baseline-bindings" then
      Check_Baseline_Bindings (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument (1) = "check-baseline-format" then
      declare
         Parsed : constant Phase12_Baseline.Bindings := Phase12_Baseline.Parse
           (Read_Text (Ada.Command_Line.Argument (2)));
         pragma Unreferenced (Parsed);
      begin
         Ada.Text_IO.Put_Line ("baseline envelope valid; producer evidence has not been verified");
      end;
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument (1) = "--version" then
      Ada.Text_IO.Put_Line ("phase12-native 1");
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 3 and then Ada.Command_Line.Argument (1) = "verify-producer" then
      Verify_Producer (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 3 and then Ada.Command_Line.Argument (1) = "probe-producer" then
      Verify_Producer (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3), Probe => True);
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 3 and then Ada.Command_Line.Argument (1) = "resolve-producer" then
      Resolve_Producer (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
      return;
   end if;
   if Ada.Command_Line.Argument_Count in 2 .. 3 and then Ada.Command_Line.Argument (1) = "inspect-producer" then
      Inspect_Producer
        (Ada.Command_Line.Argument (2),
         (if Ada.Command_Line.Argument_Count = 3 then Ada.Command_Line.Argument (3) else Producer_Profile));
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument (1) = "prepare-producer" then
      Prepare_Producer (Ada.Command_Line.Argument (2));
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 3 and then Ada.Command_Line.Argument (1) = "producer-result" then
      Producer_Result (Ada.Command_Line.Argument (2), Ada.Command_Line.Argument (3));
      return;
   end if;
   Check (Ada.Command_Line.Argument_Count >= 2,
          "usage: phase12_native check|register|verify CATALOG ... | verify-producer PROJECT COMMIT"
          & " | resolve-producer PROJECT REFERENCE"
          & " | prepare-component CATALOG PROJECT TEMPLATE PRODUCERS MODEL TASK-ID"
          & " | verify-components PROJECT PRODUCERS");
   Check (Ada.Command_Line.Argument (1) in "check" | "register" | "verify" | "repair-registration" | "start-baseline",
          "unsupported command");
   Check ((Ada.Command_Line.Argument (1) = "check" and then Ada.Command_Line.Argument_Count = 2)
          or else (Ada.Command_Line.Argument (1) in "register" | "repair-registration" | "start-baseline"
                   and then Ada.Command_Line.Argument_Count = 4)
          or else (Ada.Command_Line.Argument (1) = "verify" and then Ada.Command_Line.Argument_Count = 5),
          "incorrect command arguments");
   Validate (Ada.Command_Line.Argument (2));
   if Ada.Command_Line.Argument (1) = "check" then
      Ada.Text_IO.Put_Line ("Phase 12 catalogue: 94 tasks, 19 requirements, acyclic qualified dependencies");
      return;
   end if;
   Check (Ada.Command_Line.Argument_Count >= 4, "native registration requires project and template");
   if Ada.Command_Line.Argument (1) = "verify" and then Ada.Command_Line.Argument (5) = Snapshot_Id then
      Check (False, "registration verification cannot certify the snapshot audit");
   end if;
   Open_Project (Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4));
   if Ada.Command_Line.Argument (1) = "repair-registration" then Repair_Duplicates; end if;
   Register;
   Check_Consistency;
   if Ada.Command_Line.Argument (1) = "start-baseline" then
      Check (F.Tasks.State_Of (Native, Task_Ids ("TASK-1200-01")) = "complete", "repository baseline must complete");
      Start_Task ("TASK-1200-03");
      Ada.Text_IO.Put_Line ("TASK-1200-03 " & Task_Ids ("TASK-1200-03") & " " &
                            F.Tasks.State_Of (Native, Task_Ids ("TASK-1200-03")));
   elsif Ada.Command_Line.Argument (1) = "verify" then
      Check (Ada.Command_Line.Argument_Count = 5, "verification requires programme task ID");
      Verify (Ada.Command_Line.Argument (5));
   else
      Check (Ada.Command_Line.Argument (1) in "register" | "repair-registration", "unsupported command");
      for Cursor in Task_Ids.Iterate loop
         Ada.Text_IO.Put_Line (Maps.Key (Cursor) & "=" & Maps.Element (Cursor));
      end loop;
   end if;
   F.Stores.Close (Native);
exception
   when Error : others =>
      F.Stores.Close (Native);
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Message (Error));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Phase12_Native;
