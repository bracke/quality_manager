with Ada.Command_Line;
with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with GNAT.SHA256;
with Interfaces;
with Hostkit.Metadata;
with Quality_Manager.Native_Workflows;
with Quality_Manager.Project_Onboarding;
with Quality_Manager.Policies;
with Quality_Manager.Config;
with Quality_Manager.Storage.Schema;
with Quality_Manager.Storage.Records;
with Quality_Manager.Identities;
with Quality_Manager.Journal;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Results;
with Quality_Manager.Storage;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Model_Runner.Errors;
with Model_Runner.Framework.Stores;
with Model_Runner.Framework.Tasks;
with Quality_Manager.Integrations.Processes;

--  Real supported SDK boundary tests. Every writable fixture is below the explicit isolated test root.
procedure QM_Native_Workflow_Tests is
   package D renames Jsonlib.Documents;
   package P renames Quality_Manager.Integrations.Processes;
   package S renames Model_Runner.Framework.Stores;
   package T renames Model_Runner.Framework.Tasks;
   package E renames Model_Runner.Errors;
   use type AUnit.Status;
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Fixture);
   Helper : Unbounded_String;
   Templates : Unbounded_String;
   Sandbox : Unbounded_String;
   Sequence : Natural := 0;
   SDK_Revision : constant String := "5d6137576611350327a96837c9630f16f87ffe1b";

   function Hash (Path : String) return String is
      File : Ada.Streams.Stream_IO.File_Type;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. 65_536);
      Last : Ada.Streams.Stream_Element_Offset;
      Context : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
   begin
      Ada.Streams.Stream_IO.Open (File, Ada.Streams.Stream_IO.In_File, Path);
      while not Ada.Streams.Stream_IO.End_Of_File (File) loop
         Ada.Streams.Stream_IO.Read (File, Buffer, Last);
         GNAT.SHA256.Update (Context, Buffer (1 .. Last));
      end loop;
      Ada.Streams.Stream_IO.Close (File);
      return GNAT.SHA256.Digest (Context);
   end Hash;

   procedure Put (Path, Text : String) is
      File : Ada.Streams.Stream_IO.File_Type;
   begin
      Ada.Streams.Stream_IO.Create (File, Ada.Streams.Stream_IO.Out_File, Path);
      String'Write (Ada.Streams.Stream_IO.Stream (File), Text);
      Ada.Streams.Stream_IO.Close (File);
   end Put;

   function Tree (Root : String; Include_Native : Boolean := True) return String is
      package Maps is new Ada.Containers.Indefinite_Ordered_Maps (String, String);
      Files : Maps.Map;
      Text : Unbounded_String;
      procedure Walk (Directory, Prefix : String) is
         Search : Ada.Directories.Search_Type;
         Entry_Item : Ada.Directories.Directory_Entry_Type;
         use type Ada.Directories.File_Kind;
      begin
         Ada.Directories.Start_Search (Search, Directory, "*");
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Entry_Item);
            declare
               Name : constant String := Ada.Directories.Simple_Name (Entry_Item);
               Path : constant String := Ada.Directories.Full_Name (Entry_Item);
               Relative : constant String := Prefix & "/" & Name;
            begin
               if Name not in "." | ".." and then (Include_Native or else Name /= ".model_runner") then
                  if Ada.Directories.Kind (Entry_Item) = Ada.Directories.Directory then
                     Walk (Path, Relative);
                  else
                     Files.Insert (Relative, Hash (Path));
                  end if;
               end if;
            end;
         end loop;
         Ada.Directories.End_Search (Search);
      end Walk;
   begin
      Walk (Root, "");
      for Position in Files.Iterate loop
         Append (Text, Maps.Key (Position) & ASCII.NUL & Maps.Element (Position) & ASCII.NUL);
      end loop;
      return GNAT.SHA256.Digest (To_String (Text));
   end Tree;

   function Project (Name : String; With_Source : Boolean := True) return String is
      Root : constant String := To_String (Sandbox) & "/" & Name;
   begin
      Assert (not Ada.Directories.Exists (Root), "each SDK contract case owns a fresh root");
      Ada.Directories.Create_Path (Root);
      if With_Source then
         Ada.Directories.Create_Path (Root & "/src");
         Put (Root & "/alire.toml", "name = ""kept_project""" & ASCII.LF & "version = ""0.1.0""");
         Put (Root & "/src/kept.adb", "procedure Kept is begin null; end Kept;" & ASCII.LF);
      end if;
      return Root;
   end Project;

   procedure Text (Doc : in out D.Document; Name, Value : String) is
   begin
      Doc.Set_Member (Doc.Root, Name, Doc.New_String (Value));
   end Text;

   function Request (Root : String) return D.Document is
   begin
      return Doc : D.Document do
      Doc.Set_Root (Doc.New_Object);
      Doc.Set_Member (Doc.Root, "schema_version", Doc.New_Integer (1));
      Text (Doc, "kind", "native-workflow-request-v1");
      Text (Doc, "action", "inspect");
      Text (Doc, "project_path", Root);
      Text (Doc, "expected_state", "unknown");
      Text (Doc, "expected_project_identity", "");
      Text (Doc, "operation_binding", [1 .. 64 => 'a']);
      Text (Doc, "templates_root", To_String (Templates));
      Text (Doc, "generic_sha256", Hash (To_String (Templates) & "/generic.template"));
      Text (Doc, "development_sha256", Hash (To_String (Templates) & "/standard-development.template"));
      Text (Doc, "expected_plan_sha256", "");
      Doc.Set_Member (Doc.Root, "allow_create", Doc.New_Boolean (False));
      end return;
   end Request;

   procedure Fill_Request (Root : String; Doc : in out D.Document) is
      Original : constant D.Document := Request (Root);
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse (Jsonlib.Serializers.To_String (Original), Doc, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "reset exact request through the supported limited-document API");
   end Fill_Request;

   function Field (Doc : D.Document; Name : String) return String is
     (Doc.As_String (Doc.Member (Doc.Root, Name)));

   procedure Invoke (Doc : D.Document; Reply : out D.Document; Expected : Integer := 0) is
      Value : P.Request;
      Result : P.Execution_Result;
      Error : Jsonlib.Errors.Error_Info;
   begin
      Sequence := Sequence + 1;
      declare
         Path : constant String := To_String (Sandbox) & "/requests/"
           & Ada.Strings.Fixed.Trim (Sequence'Image, Ada.Strings.Both) & ".json";
      begin
         Put (Path, Jsonlib.Serializers.To_String (Doc));
         Value.Executable := Helper;
         Value.Working_Directory := Sandbox;
         Value.Environment.Append (To_Unbounded_String ("PATH=" & Ada.Environment_Variables.Value ("PATH")));
         Value.Arguments.Append (To_Unbounded_String ("--request"));
         Value.Arguments.Append (To_Unbounded_String (Path));
         Value.Arguments.Append (To_Unbounded_String ("--format"));
         Value.Arguments.Append (To_Unbounded_String ("json"));
         Value.Timeout_Seconds := 60;
         P.Execute (Value, Result);
      end;
      Assert (Result.Started and then not Result.Timed_Out and then not Result.Output_Exceeded,
              "native workflow helper executes as the real supported SDK boundary");
      Assert (Result.Exit_Status = Expected,
              "native workflow result: " & To_String (Result.Standard_Output) & To_String (Result.Error_Output));
      Jsonlib.Parsers.Parse (To_String (Result.Standard_Output), Reply, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "native workflow emits complete JSON");
      Assert (Field (Reply, "kind") = "native-workflow-response-v1"
              and then Field (Reply, "sdk_revision") = SDK_Revision,
              "native workflow requires its committed compatible SDK contract");
   end Invoke;

   procedure Populate_Task (Root : String) is
      Store : S.Store;
      Report : S.Recovery_Report;
      Change : S.Transaction;
      Fields : T.Field_Map;
      Status : E.Error_Info;
      Id : Unbounded_String;
   begin
      S.Open (Store, Root, Report, Status);
      Assert (E.Is_Ok (Status), "owning SDK opens isolated initialized project");
      Fields.Include ("title", "Existing task must survive onboarding");
      Fields.Include ("kind", "analysis");
      T.Create (Store, Change, Fields, "user", "", Id, Status);
      Assert (E.Is_Ok (Status), "owning SDK creates real retained task");
      S.Commit (Store, Change, Status);
      Assert (E.Is_Ok (Status), "owning SDK commits real retained task");
      S.Close (Store);
   end Populate_Task;

   procedure Check_Project_Onboarding
     (Database_Path, Root : String; Native : Quality_Manager.Native_Workflows.Plan) is separate;

   procedure Check_Create_And_Preserve (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Root : constant String := Project ("create-preserve");
      Source_Before : constant String := Tree (Root, False);
      Doc : D.Document := Request (Root);
      Reply : D.Document;
      Planned, Identity : Unbounded_String;
   begin
      Invoke (Doc, Reply);
      Assert (Field (Reply, "state") = "missing" and then not S.Is_Initialized (Root),
              "inspect absent state without initialization");
      Text (Doc, "action", "plan");
      Text (Doc, "expected_state", "missing");
      Invoke (Doc, Reply);
      Planned := To_Unbounded_String (Field (Reply, "plan_sha256"));
      Assert (Length (Planned) = 64 and then not S.Is_Initialized (Root),
              "plan exact native-only initialization without mutation");
      Text (Doc, "action", "initialize");
      Text (Doc, "expected_plan_sha256", To_String (Planned));
      Invoke (Doc, Reply, 6);
      Assert (Field (Reply, "status") = "authorization_required" and then not S.Is_Initialized (Root),
              "missing caller authority cannot initialize native state");
      Doc.Set_Member (Doc.Root, "allow_create", Doc.New_Boolean (True));
      Invoke (Doc, Reply);
      Identity := To_Unbounded_String (Field (Reply, "project_identity"));
      Assert (Field (Reply, "state") = "initialized" and then Length (Identity) > 0
              and then Reply.As_Boolean (Reply.Member (Reply.Root, "created_here")),
              "authorized exact plan initializes through the repaired owner SDK");
      Assert (Tree (Root, False) = Source_Before, "initialization preserves every existing project source byte");
      Populate_Task (Root);
      declare
         Before : constant String := Tree (Root);
      begin
         Invoke (Doc, Reply);
         Assert (Field (Reply, "state") = "adopted" and then Tree (Root) = Before,
                 "exact replay adopts only its own operation with no native writes");
         Text (Doc, "operation_binding", [1 .. 64 => 'b']);
         Invoke (Doc, Reply, 6);
         Assert (Tree (Root) = Before, "conflicting operation preserves real native tasks and histories");
         Text (Doc, "action", "inspect");
         Doc.Set_Member (Doc.Root, "allow_create", Doc.New_Boolean (False));
         Text (Doc, "expected_state", "existing");
         Text (Doc, "expected_project_identity", To_String (Identity));
         Invoke (Doc, Reply);
         Assert (Field (Reply, "state") = "existing" and then Tree (Root) = Before,
                 "existing native workflow is inspected read-only");
         Text (Doc, "expected_project_identity", "PROJECT-0000000000000000");
         Invoke (Doc, Reply, 6);
         Assert (Tree (Root) = Before, "native identity substitution refuses without modifying history");
      end;
   end Check_Create_And_Preserve;

   procedure Check_Evidence_And_Partials (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Root : constant String := Project ("evidence-refusals");
      Before : constant String := Tree (Root);
      Doc : D.Document := Request (Root);
      Reply : D.Document;
   begin
      Text (Doc, "action", "plan");
      Text (Doc, "generic_sha256", "");
      Invoke (Doc, Reply, 6);
      Assert (Tree (Root) = Before and then not S.Is_Initialized (Root), "missing template evidence refuses");
      Text (Doc, "generic_sha256", [1 .. 64 => '0']);
      Invoke (Doc, Reply, 6);
      Assert (Tree (Root) = Before, "substituted template evidence refuses before initialization");
      Fill_Request (Root, Doc);
      Doc.Set_Member (Doc.Root, "schema_version", Doc.New_Integer (2));
      Invoke (Doc, Reply, 6);
      Assert (Tree (Root) = Before, "unknown request schema refuses without mutation");
      Fill_Request (Root, Doc);
      Text (Doc, "action", "plan");
      Invoke (Doc, Reply);
      Text (Doc, "action", "initialize");
      Text (Doc, "expected_state", "missing");
      Text (Doc, "expected_plan_sha256", [1 .. 64 => '0']);
      Doc.Set_Member (Doc.Root, "allow_create", Doc.New_Boolean (True));
      Invoke (Doc, Reply, 6);
      Assert (Tree (Root) = Before and then not S.Is_Initialized (Root), "stale plan identity refuses");
      declare
         Partial : constant String := Project ("partial-native-root");
         Value : D.Document := Request (Partial);
      begin
         --  An orphan directory is a negative filesystem fixture, not a forged native schema record.
         Ada.Directories.Create_Path (Partial & "/.model_runner");
         Put (Partial & "/.model_runner/unrelated-orphan", "unrelated retained bytes");
         declare
            Kept : constant String := Tree (Partial);
         begin
            Text (Value, "action", "initialize");
            Value.Set_Member (Value.Root, "allow_create", Value.New_Boolean (True));
            Invoke (Value, Reply, 6);
            Assert (Tree (Partial) = Kept and then not S.Is_Initialized (Partial),
                    "partial state is preserved without repair, overwrite or migration");
         end;
      end;
   end Check_Evidence_And_Partials;

   procedure Check_Coordinator_Authority (Item : in out Fixture) is
      pragma Unreferenced (Item);
      package N renames Quality_Manager.Native_Workflows;
      package Q renames Quality_Manager.Results;
      package DB renames Quality_Manager.Storage;
      use type Q.Result_Kind;
      use type Interfaces.Unsigned_64;
      Root : constant String := Project ("coordinator-authority");
      Operator_Root : constant String := To_String (Sandbox) & "/operator";
      Policy_Path : constant String := Operator_Root & "/policy.json";
      Request_Path : constant String := Operator_Root & "/request.json";
      Plan_Path : constant String := Operator_Root & "/plan.json";
      Grant_Path : constant String := Operator_Root & "/grant.json";
      Doc, Policy, Authority : D.Document;
      Store : DB.Store;
      Result, Closed : Q.Operation_Result;
      Value, Again : N.Plan;
      Id, Stable, Database_Before : Unbounded_String;
      Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
        (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));

      function Cancelled return Boolean is (True);

      procedure Save (Path : String; Doc : D.Document) is
      begin
         Put (Path, Jsonlib.Serializers.To_String (Doc));
         Assert (Hostkit.Metadata.Set_Permissions (Path, 8#600#), "operator input has private permissions");
      end Save;

      procedure Header (Doc : in out D.Document; Kind : String) is
      begin
         Doc.Set_Root (Doc.New_Object);
         Doc.Set_Member (Doc.Root, "schema_version", Doc.New_Integer (1));
         Text (Doc, "kind", Kind);
      end Header;

      procedure Sign is
      begin
         if Ada.Directories.Exists (Grant_Path & ".sig") then
            Ada.Directories.Delete_File (Grant_Path & ".sig");
         end if;
         Save (Grant_Path, Authority);
         Quality_Manager.Release_Artifacts.Sign (Grant_Path, Operator_Root & "/private.key", Result);
         Assert (Result.Kind = Q.Success, "isolated operator signs exact native initialization grant");
      end Sign;

      procedure Refuse_Apply (At_Time : Interfaces.Unsigned_64 := Now) is
         Before : constant String := Tree (Root);
         Carrier : constant String := Hash (Operator_Root & "/coordinator.db");
      begin
         N.Apply (Again, Grant_Path, At_Time, Result);
         Assert (Result.Kind /= Q.Success and then Tree (Root) = Before,
                 "refused authority preserves every existing project byte");
         Assert (Hash (Operator_Root & "/coordinator.db") = Carrier,
                 "authority refusal precedes coordinator mutation");
      end Refuse_Apply;
   begin
      Assert (not N.Ready (Value) and then N.Encode (Value) = "" and then N.Fingerprint (Value) = "",
              "default initialization plan grants no authority");
      Ada.Directories.Create_Directory (Operator_Root);
      Assert (Hostkit.Metadata.Set_Permissions (Operator_Root, 8#700#), "isolated operator directory is private");
      DB.Open (Store, Operator_Root & "/coordinator.db", True, Result);
      Assert (Result.Kind = Q.Success, "fixture uses a real supported coordinator store");
      Id := To_Unbounded_String (DB.Identity (Store));
      DB.Close (Store, Closed);
      Assert (Closed.Kind = Q.Success, "coordinator fixture closes before external work");
      Quality_Manager.Release_Artifacts.Generate_Keypair
        (Operator_Root & "/private.key", Operator_Root & "/public.key", Result);
      Assert (Result.Kind = Q.Success, "actual independent test signing key generated");
      Header (Doc, "native-workflow-project-request");
      Text (Doc, "project_path", Root);
      Text (Doc, "expected_project_identity", "");
      Save (Request_Path, Doc);
      N.Prepare (Request_Path, Policy_Path, Value, Result);
      Assert (Result.Kind /= Q.Success and then not N.Ready (Value) and then not S.Is_Initialized (Root),
              "missing independent policy cannot prepare creation authority");
      Header (Policy, "native-workflow-policy");
      Text (Policy, "project_path", Root);
      Text (Policy, "coordinator_database", Operator_Root & "/coordinator.db");
      Text (Policy, "coordinator_identity", To_String (Id));
      Text (Policy, "helper_path", To_String (Helper));
      Text (Policy, "helper_sha256", Hash (To_String (Helper)));
      Text (Policy, "templates_root", To_String (Templates));
      Text (Policy, "generic_sha256", Hash (To_String (Templates) & "/generic.template"));
      Text (Policy, "development_sha256", Hash (To_String (Templates) & "/standard-development.template"));
      Text (Policy, "sdk_revision", SDK_Revision);
      Text (Policy, "operator_public_key", Operator_Root & "/public.key");
      Text (Policy, "operator_public_key_sha256", Hash (Operator_Root & "/public.key"));
      Policy.Set_Member (Policy.Root, "maximum_grant_seconds", Policy.New_Integer (300));
      Policy.Set_Member (Policy.Root, "activation", Policy.New_Boolean (False));
      Save (Policy_Path, Policy);
      declare
         Correct : constant String := Jsonlib.Serializers.To_String (Policy);
         Before : constant String := Tree (Root);
         Carrier : constant String := Hash (Operator_Root & "/coordinator.db");
         procedure Refuse_Policy is
         begin
            Save (Policy_Path, Policy);
            N.Prepare (Request_Path, Policy_Path, Value, Result);
            Assert (Result.Kind /= Q.Success and then not N.Ready (Value) and then Tree (Root) = Before
                    and then Hash (Operator_Root & "/coordinator.db") = Carrier,
                    "unsupported or substituted policy evidence refuses before project and coordinator writes");
            declare
               Error : Jsonlib.Errors.Error_Info;
            begin
               Jsonlib.Parsers.Parse (Correct, Policy, Error);
               Assert (not Jsonlib.Errors.Failed (Error), "restore exact independent fixture policy");
            end;
         end Refuse_Policy;
      begin
         declare
            Fixture : constant String := Ada.Directories.Containing_Directory (Ada.Command_Line.Command_Name)
              & "/qm_native_workflow_incompatible_fixture";
         begin
            Text (Policy, "helper_path", Fixture);
            Text (Policy, "helper_sha256", Hash (Fixture));
            Refuse_Policy;
         end;
         Text (Policy, "sdk_revision", [1 .. 40 => '0']);
         Refuse_Policy;
         Text (Policy, "helper_sha256", [1 .. 64 => '0']);
         Refuse_Policy;
         Text (Policy, "generic_sha256", [1 .. 64 => '0']);
         Refuse_Policy;
         Text (Policy, "development_sha256", [1 .. 64 => '0']);
         Refuse_Policy;
         Text (Policy, "operator_public_key_sha256", [1 .. 64 => '0']);
         Refuse_Policy;
         Text (Policy, "coordinator_identity", "substituted-coordinator");
         Refuse_Policy;
         Policy.Set_Member (Policy.Root, "activation", Policy.New_Boolean (True));
         Refuse_Policy;
         Policy.Set_Member (Policy.Root, "maximum_grant_seconds", Policy.New_Integer (0));
         Refuse_Policy;
         Save (Policy_Path, Policy);
      end;
      Database_Before := To_Unbounded_String (Hash (Operator_Root & "/coordinator.db"));
      N.Prepare (Request_Path, Policy_Path, Value, Result);
      Assert (Result.Kind = Q.Success and then N.Ready (Value) and then not S.Is_Initialized (Root),
              "prepare inspects missing state and carries a complete native-only plan: " & Q.Message (Result));
      Assert (Hash (Operator_Root & "/coordinator.db") = To_String (Database_Before),
              "planning performs no coordinator writes");
      Stable := To_Unbounded_String (N.Encode (Value));
      Put (Plan_Path, To_String (Stable));
      N.Load (Plan_Path, Policy_Path, Again, Result);
      Assert (Result.Kind = Q.Success and then N.Fingerprint (Again) = N.Fingerprint (Value),
              "exported intent reloads without changing its operation identity");
      Refuse_Apply;
      Header (Authority, "native-workflow-authorization");
      Text (Authority, "purpose", "initialize-only");
      Text (Authority, "plan_sha256", N.Fingerprint (Value));
      Text (Authority, "policy_sha256", Hash (Policy_Path));
      Authority.Set_Member (Authority.Root, "issued_at", Authority.New_Integer (Long_Long_Integer (Now - 1)));
      Authority.Set_Member (Authority.Root, "expires_at", Authority.New_Integer (Long_Long_Integer (Now + 200)));
      Sign;
      Refuse_Apply (Now + 200);
      Text (Authority, "plan_sha256", [1 .. 64 => '0']);
      Sign;
      Refuse_Apply;
      Text (Authority, "plan_sha256", N.Fingerprint (Value));
      Sign;
      N.Apply (Again, Grant_Path, Now, Result);
      Assert (Result.Kind = Q.Success and then S.Is_Initialized (Root),
              "independently signed exact intent initializes through actual owner SDK: " & Q.Message (Result));
      Populate_Task (Root);
      declare
         Before : constant String := Tree (Root);
      begin
         N.Apply (Again, Grant_Path, Now, Result);
         Assert (Result.Kind = Q.Success and then Tree (Root) = Before,
                 "durable exact replay retains the same native identity, tasks and history");
      end;
      declare
         Native_Store : S.Store;
         Status : E.Error_Info;
         Identity : Unbounded_String;
         Before : constant String := Tree (Root);
         Carrier : constant String := Hash (Operator_Root & "/coordinator.db");
      begin
         S.Open_To_Read (Native_Store, Root, Status);
         Assert (E.Is_Ok (Status), "existing workflow has a persistent owner identity");
         Identity := To_Unbounded_String (S.Project_Id (Native_Store));
         S.Close (Native_Store);
         Text (Doc, "expected_project_identity", To_String (Identity));
         Save (Request_Path, Doc);
         N.Prepare (Request_Path, Policy_Path, Value, Result);
         Assert (Result.Kind = Q.Success and then N.Ready (Value), "existing workflow plans read-only inspection");
         N.Apply (Value, Operator_Root & "/absent-grant.json", Now, Result);
         Assert (Result.Kind = Q.Success and then Tree (Root) = Before
                 and then Hash (Operator_Root & "/coordinator.db") = Carrier,
                 "existing native state needs no creation grant and causes no project or coordinator writes");
         Check_Project_Onboarding (Operator_Root & "/coordinator.db", Root, Value);
         Text (Doc, "expected_project_identity", "substituted-owner");
         Save (Request_Path, Doc);
         N.Prepare (Request_Path, Policy_Path, Value, Result);
         Assert (Result.Kind /= Q.Success and then not N.Ready (Value) and then Tree (Root) = Before,
                 "coordinator rejects a substituted persistent native identity before mutation");
         Text (Doc, "expected_project_identity", "");
      end;
      declare
         Recovery_Root : constant String := Project ("coordinator-recovery");
         Encoded, Wire, Observed, Reply : D.Document;
         Error : Jsonlib.Errors.Error_Info;
         Generation : Interfaces.Unsigned_64 := 0;
         Resource : constant String := "native-workflow:" & GNAT.SHA256.Digest (Recovery_Root);
         Operation : Quality_Manager.Identities.Operation_Id;
      begin
         Text (Doc, "project_path", Recovery_Root);
         Save (Request_Path, Doc);
         Text (Policy, "project_path", Recovery_Root);
         Save (Policy_Path, Policy);
         N.Prepare (Request_Path, Policy_Path, Value, Result);
         Assert (Result.Kind = Q.Success and then N.Ready (Value), "prepare isolated recovery case");
         Again := Value;
         Text (Authority, "plan_sha256", N.Fingerprint (Value));
         Text (Authority, "policy_sha256", Hash (Policy_Path));
         Sign;
         N.Apply (Value, Grant_Path, Now, Result, Cancelled'Unrestricted_Access);
         Assert (Result.Kind = Q.Interrupted and then not S.Is_Initialized (Recovery_Root),
                 "cancellation before invocation cannot initialize native state");
         DB.Open (Store, Operator_Root & "/coordinator.db", True, Result, Require_Existing => True);
         Assert (Result.Kind = Q.Success, "supported store opens for competing lease fixture");
         DB.Acquire_Exclusive_Lease (Store, Resource, "competing-owner", Now, Now + 100, Generation, Result);
         Assert (Result.Kind = Q.Success, "real competing initializer holds the exclusive coordinator lease");
         DB.Close (Store, Closed);
         N.Apply (Value, Grant_Path, Now, Result);
         Assert (Result.Kind /= Q.Success and then not S.Is_Initialized (Recovery_Root),
                 "a live competing lease prevents native initialization");
         DB.Open (Store, Operator_Root & "/coordinator.db", True, Result, Require_Existing => True);
         Assert (Result.Kind = Q.Success, "competing fixture reopens its store");
         DB.Release_Lease (Store, Resource, "competing-owner", Generation, Result);
         Assert (Result.Kind = Q.Success, "competing fixture releases only its own generation");
         Operation := Quality_Manager.Identities.Operation_Identity ("native-workflow", N.Fingerprint (Value));
         DB.Prepare_Operation
           (Store, Operation, "native-workflow-initialization", N.Fingerprint (Value), Recovery_Root,
            Result, Request_Binding => N.Encode (Value));
         Assert (Result.Kind = Q.Success, "supported coordinator journal persists exact pre-invocation intent");
         DB.Advance_Operation
           (Store, Operation, Quality_Manager.Journal.Prepared, Quality_Manager.Journal.Invoking,
            Recovery_Root, "", Result);
         Assert (Result.Kind = Q.Success, "supported coordinator journal records interrupted invocation boundary");
         DB.Close (Store, Closed);
         Jsonlib.Parsers.Parse (N.Encode (Value), Encoded, Error);
         Assert (not Jsonlib.Errors.Failed (Error), "decode retained complete coordinator intent");
         Jsonlib.Parsers.Parse (Field (Encoded, "native_request_json"), Wire, Error);
         Assert (not Jsonlib.Errors.Failed (Error), "decode exact supported owner request");
         Jsonlib.Parsers.Parse (Field (Encoded, "observation_json"), Observed, Error);
         Assert (not Jsonlib.Errors.Failed (Error), "decode exact pre-invocation observation");
         Text (Wire, "action", "initialize");
         Text (Wire, "expected_plan_sha256", Field (Observed, "plan_sha256"));
         Wire.Set_Member (Wire.Root, "allow_create", Wire.New_Boolean (True));
         --  Actual SDK invocation, followed by a simulated loss of its local acknowledgement.
         --  This is recovery-fixture evidence, with no production or real-model credit.
         Invoke (Wire, Reply);
         Populate_Task (Recovery_Root);
         declare
            Before : constant String := Tree (Recovery_Root);
         begin
            N.Apply (Value, Grant_Path, Now, Result);
            Assert (Result.Kind = Q.Success and then Tree (Recovery_Root) = Before,
                    "interrupted invocation reconciles only its own exact SDK operation without native writes");
         end;
      end;
      Text (Policy, "helper_sha256", [1 .. 64 => '0']);
      Save (Policy_Path, Policy);
      N.Load (Plan_Path, Policy_Path, Again, Result);
      Assert (Result.Kind /= Q.Success and then not N.Ready (Again),
              "changed independent policy invalidates exported authority");
   end Check_Coordinator_Authority;

   procedure Check_Capacity (Item : in out Fixture) is separate;
   procedure Check_Resources (Item : in out Fixture) is separate;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Tests : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Tests.Add_Test (Caller.Create ("native-only create, exact replay and existing task preservation",
                                     Check_Create_And_Preserve'Access));
      Tests.Add_Test (Caller.Create ("native initialization evidence, stale plan and partial-state refusals",
                                     Check_Evidence_And_Partials'Access));
      Tests.Add_Test (Caller.Create ("independent native initialization authority and durable replay",
                                     Check_Coordinator_Authority'Access));
      Tests.Add_Test (Caller.Create ("capacity sampling and conservative estimates", Check_Capacity'Access));
      Tests.Add_Test (Caller.Create ("resource capabilities and checked model plans", Check_Resources'Access));
      return Tests;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Ada.Command_Line.Argument_Count /= 3 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   Helper := To_Unbounded_String (Ada.Command_Line.Argument (1));
   Templates := To_Unbounded_String (Ada.Command_Line.Argument (2));
   Sandbox := To_Unbounded_String (Ada.Command_Line.Argument (3));
   Assert (not Ada.Directories.Exists (To_String (Sandbox)), "test root must be newly selected and isolated");
   Ada.Directories.Create_Path (To_String (Sandbox) & "/requests");
   Assert (Hostkit.Metadata.Set_Permissions (To_String (Sandbox), 8#700#), "isolated private test sandbox");
   if Execute (Reporter) = AUnit.Failure then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure); end if;
end QM_Native_Workflow_Tests;
