with Ada.Command_Line;
with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Release_Policy;
with Quality_Manager.Reproducibility;
with Quality_Manager.Results;
with Model_Runner.Errors;
with Model_Runner.Framework;
with Model_Runner.Framework.Configurations;
with Model_Runner.Framework.Records;
with Model_Runner.Framework.Stores;
with Model_Runner.Framework.Tasks;
with Model_Runner.Framework.Work;

--  Explicit integration acceptance suite; run from the quality_manager root after building phase12_native.
procedure Phase12_Component_Receipts_Tests is
   package P renames Quality_Manager.Integrations.Processes;
   package R renames Quality_Manager.Reproducibility;
   use type AUnit.Status;
   use type Quality_Manager.Results.Result_Kind;
   Root : constant String := Ada.Directories.Current_Directory;
   Catalogue : constant String := Root & "/docs/phase12/task-catalog.json";
   Template : constant String := Root & "/docs/phase12/native-workflow.template";
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with record
      Workspace : Unbounded_String;
   end record;
   overriding procedure Set_Up (Item : in out Fixture);
   overriding procedure Tear_Down (Item : in out Fixture);
   package Caller is new AUnit.Test_Caller (Fixture);

   procedure Write (Path, Value : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Value);
      Ada.Text_IO.Close (File);
   end Write;

   overriding procedure Set_Up (Item : in out Fixture) is
      Result : Quality_Manager.Results.Operation_Result;
   begin
      R.Prepare_Clean_Workspace (Root, 12_099, Item.Workspace, Result, Copy_Source => False);
      Assert (Result.Kind = Quality_Manager.Results.Success, "private test workspace: " &
              Quality_Manager.Results.Message (Result));
      Ada.Directories.Create_Directory (To_String (Item.Workspace) & "/tree");
      Write (To_String (Item.Workspace) & "/tree/authored.txt", "preserve existing authored content");
   end Set_Up;

   overriding procedure Tear_Down (Item : in out Fixture) is
      Result : Quality_Manager.Results.Operation_Result;
   begin
      if Length (Item.Workspace) > 0 then
         R.Remove_Workspace (To_String (Item.Workspace), 12_099, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "owned acceptance workspace cleanup");
      end if;
   end Tear_Down;

   function Run (Item : Fixture; Command, Path : String) return P.Execution_Result is
      Request : P.Request;
      Result : P.Execution_Result;
   begin
      Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
      Request.Working_Directory := To_Unbounded_String (Root);
      Request.Timeout_Seconds := 300;
      Request.Arguments.Append (To_Unbounded_String (Command));
      Request.Arguments.Append (To_Unbounded_String (Path));
      if Command = "register" then
         Request.Arguments.Append (Item.Workspace & "/tree");
         Request.Arguments.Append (To_Unbounded_String (Template));
      end if;
      P.Execute (Request, Result);
      Assert (Result.Started and then not Result.Timed_Out and then not Result.Output_Exceeded,
              "native acceptance process did not complete: " & To_String (Result.Error_Output));
      return Result;
   end Run;

   procedure Component_Refusals (Item : in out Fixture) is
      package F renames Model_Runner.Framework;
      Tree : constant String := To_String (Item.Workspace) & "/tree";
      Initial : constant P.Execution_Result := Run (Item, "register", Catalogue);
      Store : F.Stores.Store;
      Status : Model_Runner.Errors.Error_Info;
      Source_Before : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Tree & "/authored.txt");

      function Snapshot return String is
         Value : F.Records.Item;
         Text : Unbounded_String;
      begin
         F.Stores.Open_To_Read (Store, Tree, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "read component refusal snapshot");
         F.Configurations.Read (Store, Value, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "read component authority");
         Append (Text, F.Records.Serialize (Value));
         for Id of F.Tasks.List (Store) loop
            F.Tasks.Definition (Store, Id, Value, Status);
            Assert (Model_Runner.Errors.Is_Ok (Status), "read exact programme definition");
            Append (Text, F.Records.Serialize (Value) & F.Tasks.State_Of (Store, Id));
         end loop;
         F.Stores.Close (Store);
         return To_String (Text);
      end Snapshot;

      procedure Reject (Words : P.String_Vectors.Vector; Marker : String) is
         Request : P.Request;
         Result : P.Execution_Result;
         Before : constant String := Snapshot;
      begin
         Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
         Request.Working_Directory := To_Unbounded_String (Root);
         Request.Timeout_Seconds := 60;
         Request.Arguments := Words;
         P.Execute (Request, Result);
         Assert (Result.Started and then not Result.Timed_Out and then Result.Exit_Status /= 0
                 and then Ada.Strings.Fixed.Index (To_String (Result.Error_Output), Marker) > 0,
                 "component refusal did not retain its guard: " & To_String (Result.Error_Output));
         Assert (Snapshot = Before, "refused component audit changed task or configuration authority");
         Assert (Quality_Manager.Release_Policy.Read_Regular_File (Tree & "/authored.txt") = Source_Before,
                 "refused component audit changed authored source");
      end Reject;

      procedure Assign_Unqualified_Audit_Kind is
         Kind : constant String := "phase12_component_audit_01";
         Recovery : F.Stores.Recovery_Report;
         Settings : F.Records.Item;
         Changes : F.Configurations.Value_Maps.Map;
         Planned : F.Configurations.Change_Plan;
         Revision : Natural;
         Change : F.Stores.Transaction;
         Fields : F.Tasks.Field_Map;
         Selected : Unbounded_String;
      begin
         --  Simulate hostile operator configuration on this isolated fixture through public APIs.
         --  An audit-looking task kind supplies neither a qualified producer profile nor completion authority.
         F.Stores.Open (Store, Tree, Recovery, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "open isolated authority substitution fixture");
         F.Configurations.Read (Store, Settings, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "read original fixture task kind");
         Changes.Include ("task_kind." & Kind, F.Records.Get (Settings, "task_kind.phase12_program"));
         F.Configurations.Plan_Change (Store, Changes, Planned, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "plan simulated unqualified audit kind");
         F.Configurations.Reconfigure (Store, Planned, Revision, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "retain simulated unqualified audit kind");
         for Id of F.Tasks.List (Store) loop
            F.Tasks.Definition (Store, Id, Settings, Status);
            Assert (Model_Runner.Errors.Is_Ok (Status), "locate original component task");
            if F.Records.Get (Settings, "field.phase12_id") = "TASK-12A-01" then
               Assert (Length (Selected) = 0, "component identity must remain unique");
               Selected := To_Unbounded_String (Id);
            end if;
         end loop;
         Assert (Length (Selected) > 0, "original component task is registered");
         Fields.Include ("kind", Kind);
         F.Tasks.Revise (Store, Change, To_String (Selected), Fields, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "simulate unqualified component kind substitution");
         F.Stores.Commit (Store, Change, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "retain isolated substituted task definition");
         F.Stores.Close (Store);
      end Assign_Unqualified_Audit_Kind;
   begin
      Assert (Initial.Exit_Status = 0, "register component refusal fixture: " & To_String (Initial.Error_Output)
              & To_String (Initial.Standard_Output));
      for Id of F.Name_Lists.Vector'(["TASK-12A-00", "TASK-12A-16", "TASK-12A-0x", "TASK-12B-01"]) loop
         Reject ([To_Unbounded_String ("prepare-component"), To_Unbounded_String (Catalogue),
                  To_Unbounded_String (Tree), To_Unbounded_String (Template), Item.Workspace,
                  To_Unbounded_String ("absent-model.gguf"), To_Unbounded_String (Id)],
                 "component receipt scope is TASK-12A-01 through TASK-12A-15");
      end loop;
      Reject ([To_Unbounded_String ("verify"), To_Unbounded_String (Catalogue), To_Unbounded_String (Tree),
               To_Unbounded_String (Template), To_Unbounded_String ("TASK-12A-01")],
              "component completion requires a bounded audit task");
      Reject ([To_Unbounded_String ("check-component-evidence"), Item.Workspace,
               To_Unbounded_String (Tree & "/caller-proof.json")],
              "baseline evidence requires the committed proof location");
      Assign_Unqualified_Audit_Kind;
      Reject ([To_Unbounded_String ("verify"), To_Unbounded_String (Catalogue), To_Unbounded_String (Tree),
               To_Unbounded_String (Template), To_Unbounded_String ("TASK-12A-01")],
              "component producer verification profile has a different contract");
   end Component_Refusals;

   procedure Qualified_Preparation (Item : in out Fixture) is
      pragma Unreferenced (Item);
      package F renames Model_Runner.Framework;
      Project : constant String := Ada.Command_Line.Argument (2);
      Producers : constant String := Ada.Command_Line.Argument (3);
      Model : constant String := Ada.Command_Line.Argument (4);
      Store : F.Stores.Store;
      Status : Model_Runner.Errors.Error_Info;
      Selected : Unbounded_String;
      Settings, Definition : F.Records.Item;

      function Snapshot return String is
         Value : F.Records.Item;
         Text : Unbounded_String;
      begin
         F.Stores.Open_To_Read (Store, Project, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "open qualified preparation snapshot");
         F.Configurations.Read (Store, Value, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "read exact admission authority");
         Append (Text, F.Records.Serialize (Value));
         for Id of F.Tasks.List (Store) loop
            F.Tasks.Definition (Store, Id, Value, Status);
            Assert (Model_Runner.Errors.Is_Ok (Status), "read exact admission definition");
            Append (Text, F.Records.Serialize (Value) & F.Tasks.State_Of (Store, Id));
         end loop;
         F.Stores.Close (Store);
         return To_String (Text);
      end Snapshot;

      function Prepare (Id : String) return P.Execution_Result is
         Request : P.Request;
         Outcome : P.Execution_Result;
      begin
         Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
         Request.Working_Directory := To_Unbounded_String (Project);
         Request.Timeout_Seconds := 600;
         Request.Environment.Append
           (To_Unbounded_String ("PATH=" & Ada.Environment_Variables.Value ("PATH")));
         Request.Environment.Append (To_Unbounded_String ("HOME=/home/bent"));
         Request.Arguments :=
           [To_Unbounded_String ("prepare-component"),
            To_Unbounded_String (Project & "/docs/phase12/task-catalog.json"),
            To_Unbounded_String (Project), To_Unbounded_String (Project & "/docs/phase12/native-workflow.template"),
            To_Unbounded_String (Producers), To_Unbounded_String (Model), To_Unbounded_String (Id)];
         P.Execute (Request, Outcome);
         Assert (Outcome.Started and then not Outcome.Timed_Out, "qualified admission process completed");
         return Outcome;
      end Prepare;
   begin
      F.Stores.Open_To_Read (Store, Project, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "open actual qualified generic task");
      F.Configurations.Read (Store, Settings, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read exact generic task authority");
      Assert (F.Records.Get (Settings, "map.permission.kind.phase12_program.write_source") = "off",
              "generic programme writing must remain disabled before audit admission");
      for Id of F.Tasks.List (Store) loop
         F.Tasks.Definition (Store, Id, Definition, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "read qualified task identity");
         if F.Records.Get (Definition, "field.phase12_id") = "TASK-12A-01"
           and then F.Tasks.State_Of (Store, Id) not in "rejected" | "cancelled"
         then
            Assert (Length (Selected) = 0, "active qualified component identity is unique");
            Selected := To_Unbounded_String (Id);
            Assert (F.Records.Get (Definition, "kind") = "phase12_program"
                    and then F.Tasks.State_Of (Store, Id) in "candidate" | "accepted",
                    "qualified fixture is idle and unprepared: " & Id & " kind="
                    & F.Records.Get (Definition, "kind") & " state=" & F.Tasks.State_Of (Store, Id));
            for Dependency of F.Lines_Of (F.Records.Get (Definition, "depends_on")) loop
               Assert (F.Tasks.Counts_As (Store, F.Tasks.State_Of (Store, Dependency)) = "complete",
                       "actual bootstrap prerequisite is complete");
            end loop;
            Assert (not F.Tasks.Ready (Store, Id).Ready, "unprepared generic task cannot write its implementation");
         end if;
      end loop;
      Assert (Length (Selected) > 0, "qualified component identity exists");
      F.Stores.Close (Store);
      declare
         Prepared : constant P.Execution_Result := Prepare ("TASK-12A-01");
      begin
         Assert (Prepared.Exit_Status = 0,
                 "qualified task with complete prerequisites could not receive bounded audit authority: "
                 & To_String (Prepared.Error_Output));
      end;
      F.Stores.Open_To_Read (Store, Project, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read bounded admission result");
      F.Tasks.Definition (Store, To_String (Selected), Definition, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read bounded task definition");
      F.Configurations.Read (Store, Settings, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read bounded task authority");
      Assert (F.Records.Get (Definition, "kind") = "phase12_component_audit_01"
              and then F.Tasks.Ready (Store, To_String (Selected)).Ready,
              "native readiness must pass only after bounded audit admission");
      Assert (Ada.Strings.Fixed.Index
                (F.Records.Get (Definition, "notes"), "docs/phase12/component-proof.json") > 0,
              "audit instructions must identify the granted proof without repository exploration");
      Assert (F.Records.Get (Settings, "map.permission.kind.phase12_program.write_source") = "off",
              "admission widened generic source authority");
      Assert (F.Work.Time_Allowed (Store, To_String (Selected)) in 1 .. 1_200,
              "bounded audit execution budget is retained");
      F.Stores.Close (Store);
      declare
         Before : constant String := Snapshot;
         Refused : constant P.Execution_Result := Prepare ("TASK-12A-02");
      begin
         Assert (Refused.Exit_Status /= 0, "an incomplete prerequisite was admitted");
         Assert (Snapshot = Before, "dependency refusal changed task admission or authority");
      end;
   end Qualified_Preparation;

   procedure Qualified_Audit_Input (Item : in out Fixture) is
      pragma Unreferenced (Item);
      package F renames Model_Runner.Framework;
      Project : constant String := Ada.Command_Line.Argument (2);
      Store : F.Stores.Store;
      Status : Model_Runner.Errors.Error_Info;
      Definition : F.Records.Item;
      Found : Boolean := False;
      Request : P.Request;
      Outcome : P.Execution_Result;
      Before : constant String :=
        Quality_Manager.Release_Policy.Read_Regular_File (Project & "/docs/phase12/task-catalog.json");
   begin
      Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
      Request.Working_Directory := To_Unbounded_String (Project);
      Request.Timeout_Seconds := 600;
      Request.Environment.Append (To_Unbounded_String ("PATH=" & Ada.Environment_Variables.Value ("PATH")));
      Request.Environment.Append (To_Unbounded_String ("HOME=/home/bent"));
      Request.Arguments :=
        [To_Unbounded_String ("prepare-component"),
         To_Unbounded_String (Project & "/docs/phase12/task-catalog.json"), To_Unbounded_String (Project),
         To_Unbounded_String (Project & "/docs/phase12/native-workflow.template"),
         To_Unbounded_String (Ada.Command_Line.Argument (3)),
         To_Unbounded_String (Ada.Command_Line.Argument (4)), To_Unbounded_String ("TASK-12A-01")];
      P.Execute (Request, Outcome);
      Assert (Outcome.Started and then not Outcome.Timed_Out and then Outcome.Exit_Status = 0,
              "qualified audit input could not be prepared: " & To_String (Outcome.Error_Output));
      F.Stores.Open_To_Read (Store, Project, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read prepared audit input");
      for Id of F.Tasks.List (Store) loop
         F.Tasks.Definition (Store, Id, Definition, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "read audit definition");
         if F.Records.Get (Definition, "field.phase12_id") = "TASK-12A-01"
           and then F.Tasks.State_Of (Store, Id) = "accepted"
         then
            Found := True;
            Assert (Ada.Strings.Fixed.Index
                      (Ada.Characters.Handling.To_Lower (F.Records.Get (Definition, "title")), "audit") > 0,
                    "audit title still asks the model to implement the qualified owner component");
            Assert (F.Records.Get (Definition, "field.repository") = "[""quality_manager""]",
                    "audit work names the owner repository instead of its actual coordinator workspace");
            Assert (Ada.Strings.Fixed.Index
                      (F.Records.Get (Definition, "field.entry_files"), "docs/phase12/component-proof.json") > 0
                    and then Ada.Strings.Fixed.Index
                      (F.Records.Get (Definition, "field.entry_files"), "component-audit-TASK-12A-01.md") > 0
                    and then Ada.Strings.Fixed.Index
                      (F.Records.Get (Definition, "field.entry_files"), "src/") = 0,
                    "audit input still directs source exploration in a different owning repository");
            Assert (Ada.Strings.Fixed.Index
                      (F.Records.Get (Definition, "field.verification"), "warnings-as-errors") = 0,
                    "audit input asks the model to repeat the owning implementation's qualification");
         end if;
      end loop;
      F.Stores.Close (Store);
      Assert (Found, "prepared audit identity was not found");
      Assert (Quality_Manager.Release_Policy.Read_Regular_File
                (Project & "/docs/phase12/task-catalog.json") = Before,
              "audit preparation changed the authoritative implementation catalogue");
   end Qualified_Audit_Input;

   procedure Qualified_Audit_Recovery (Item : in out Fixture) is
      pragma Unreferenced (Item);
      package F renames Model_Runner.Framework;
      Project : constant String := Ada.Command_Line.Argument (2);
      Store : F.Stores.Store;
      Status : Model_Runner.Errors.Error_Info;
      Definition, Runtime, Settings : F.Records.Item;
      Selected : Unbounded_String;
      Generation, Last_Result, Authority, History : Unbounded_String;
      Revision : Natural;

      function Invocations return String is
         Value : F.Records.Item;
         Text : Unbounded_String;
      begin
         for Id of F.Stores.Names (Store, F.Invocations_Area) loop
            F.Stores.Read (Store, F.Invocations_Area, Id, Value, Status);
            Assert (Model_Runner.Errors.Is_Ok (Status), "read retained invocation history");
            Append (Text, F.Records.Serialize (Value));
         end loop;
         return To_String (Text);
      end Invocations;

      function Snapshot return String is
         Value : F.Records.Item;
         Text : Unbounded_String;
      begin
         F.Stores.Open_To_Read (Store, Project, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "open recovery refusal snapshot");
         F.Configurations.Read (Store, Value, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "read recovery refusal authority");
         Append (Text, F.Records.Serialize (Value));
         for Id of F.Stores.Names (Store, F.Tasks_Area) loop
            F.Stores.Read (Store, F.Tasks_Area, Id, Value, Status);
            Assert (Model_Runner.Errors.Is_Ok (Status), "read recovery refusal task history");
            Append (Text, F.Records.Serialize (Value));
         end loop;
         Append (Text, Invocations);
         F.Stores.Close (Store);
         return To_String (Text);
      end Snapshot;

      function Repair (Expected : Natural) return P.Execution_Result is
         Request : P.Request;
         Outcome : P.Execution_Result;
      begin
         Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
         Request.Working_Directory := To_Unbounded_String (Project);
         Request.Timeout_Seconds := 600;
         Request.Environment.Append (To_Unbounded_String ("PATH=" & Ada.Environment_Variables.Value ("PATH")));
         Request.Environment.Append (To_Unbounded_String ("HOME=/home/bent"));
         Request.Arguments :=
           [To_Unbounded_String ("repair-component"),
            To_Unbounded_String (Project & "/docs/phase12/task-catalog.json"), To_Unbounded_String (Project),
            To_Unbounded_String (Project & "/docs/phase12/native-workflow.template"),
            To_Unbounded_String (Ada.Command_Line.Argument (3)),
            To_Unbounded_String (Ada.Command_Line.Argument (4)), To_Unbounded_String ("TASK-12A-06"),
            To_Unbounded_String (Ada.Strings.Fixed.Trim (Expected'Image, Ada.Strings.Both))];
         P.Execute (Request, Outcome);
         Assert (Outcome.Started and then not Outcome.Timed_Out, "explicit audit recovery process completed");
         return Outcome;
      end Repair;

      procedure Refuse (Expected : Natural) is
         Before : constant String := Snapshot;
         Outcome : constant P.Execution_Result := Repair (Expected);
      begin
         Assert (Outcome.Exit_Status /= 0, "stale or repeated audit recovery was accepted");
         Assert (Snapshot = Before, "refused recovery changed tasks, history or configuration");
      end Refuse;
   begin
      F.Stores.Open_To_Read (Store, Project, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "open retained failed audit fixture");
      for Id of F.Tasks.List (Store) loop
         F.Tasks.Definition (Store, Id, Definition, Status);
         Assert (Model_Runner.Errors.Is_Ok (Status), "read failed audit identity");
         if F.Records.Get (Definition, "field.phase12_id") = "TASK-12A-06"
           and then F.Tasks.State_Of (Store, Id) not in "rejected" | "cancelled"
         then
            Assert (Length (Selected) = 0, "failed audit identity is unique");
            Selected := To_Unbounded_String (Id);
         end if;
      end loop;
      Assert (Length (Selected) > 0, "failed audit exists");
      F.Tasks.Definition (Store, To_String (Selected), Definition, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read legacy audit revision");
      Revision := F.Records.Revision (Definition);
      Assert (F.Tasks.State_Of (Store, To_String (Selected)) = "blocked", "fixture retains the real failure");
      F.Stores.Read (Store, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read retained failed generation");
      Generation := To_Unbounded_String (F.Records.Get (Runtime, "generation"));
      Last_Result := To_Unbounded_String (F.Records.Get (Runtime, "last_result"));
      Assert (Generation = "1" and then Length (Last_Result) > 0, "fixture retains generation one and its result");
      F.Configurations.Read (Store, Settings, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read exact recovery authority");
      Authority := To_Unbounded_String (F.Records.Serialize (Settings));
      History := To_Unbounded_String (Invocations);
      F.Stores.Close (Store);
      Refuse (Revision + 1);
      declare
         Outcome : constant P.Execution_Result := Repair (Revision);
      begin
         Assert (Outcome.Exit_Status = 0,
                 "explicit legacy audit recovery failed: " & To_String (Outcome.Error_Output));
      end;
      F.Stores.Open_To_Read (Store, Project, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read recovered audit");
      F.Tasks.Definition (Store, To_String (Selected), Definition, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read recovered audit definition");
      Assert (F.Records.Revision (Definition) = Revision + 1
              and then F.Records.Get (Definition, "title") = "TASK-12A-06: Audit qualified component receipts",
              "recovery did not make exactly one corrected definition revision");
      Assert (F.Tasks.State_Of (Store, To_String (Selected)) = "accepted"
              and then F.Tasks.Ready (Store, To_String (Selected)).Ready,
              "recovered audit is not ready through native eligibility");
      F.Stores.Read (Store, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read recovered generation");
      Assert (F.Records.Get (Runtime, "generation") = Generation
              and then F.Records.Get (Runtime, "last_result") = Last_Result,
              "recovery reset generation or replaced its failed result");
      F.Configurations.Read (Store, Settings, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read retained recovery authority");
      Assert (F.Records.Serialize (Settings) = Authority, "recovery changed permissions, gates or budgets");
      Assert (Invocations = History, "definition recovery changed or created model invocations");
      Assert (F.Work.Time_Allowed (Store, To_String (Selected)) = 1_200, "recovery changed the execution cap");
      F.Stores.Close (Store);
      Refuse (Revision);
      Refuse (Revision + 1);
   end Qualified_Audit_Recovery;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      if Ada.Command_Line.Argument_Count = 4 then
         if Ada.Command_Line.Argument (1) = "--recovery-fixture" then
            Result.Add_Test (Caller.Create ("explicit audit recovery preserves failed generation and authority",
                                           Qualified_Audit_Recovery'Access));
            return Result;
         end if;
         if Ada.Command_Line.Argument (1) = "--qualified-fixture" then
            Result.Add_Test (Caller.Create ("qualified component admission preserves dependency and write boundaries",
                                           Qualified_Preparation'Access));
         end if;
         Result.Add_Test (Caller.Create ("qualified component audits describe local receipt work only",
                                        Qualified_Audit_Input'Access));
      else
         Result.Add_Test (Caller.Create ("component audits retain authority on all refused completion paths",
                                        Component_Refusals'Access));
      end if;
      return Result;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Ada.Command_Line.Argument_Count /= 0
     and then not (Ada.Command_Line.Argument_Count = 4
                   and then Ada.Command_Line.Argument (1) in
                     "--qualified-fixture" | "--audit-input-fixture" | "--recovery-fixture")
   then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "usage: phase12_component_receipts_tests");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   if Execute (Reporter) = AUnit.Failure then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Phase12_Component_Receipts_Tests;
