with Quality_Manager.Health;
with Quality_Manager.Maintenance.Supervised;
with Quality_Manager.Maintenance.Service;
separate (Quality_Manager_Test_Suite)
procedure Test_Deployment_Installation (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package I renames Quality_Manager.Deployment.Installation;
   package D renames Jsonlib.Documents;
   Root : constant String := "/tmp/qm-phase12-deployment-inspection";
   Operator_Root : constant String := "/tmp/qm-phase12-installation-operator";
   Fixture_Path : constant String := Ada.Directories.Current_Directory & "/bin/qm_adapter_fixture";
   External_Helper : constant String := Operator_Root & "/reviewed-identity-helper";
   Config_Path : constant String := Operator_Root & "/production.json";
   Evidence_Path : constant String := Operator_Root & "/evidence.json";
   Request_Path : constant String := Operator_Root & "/request.json";
   Policy_Path : constant String := Operator_Root & "/policy.json";
   Plan_Path : constant String := Operator_Root & "/plan.json";
   Authority_Path : constant String := Operator_Root & "/authorization.json";
   Doc, Evidence, Request, Policy, Authority : D.Document;
   Store : Quality_Manager.Storage.Store;
   Result : Quality_Manager.Results.Operation_Result;
   Value, Again : I.Plan;
   Coordinator_Id, Stable, Bundle : Unbounded_String;
   User_Id : Hostkit.Metadata.Account_Id;
   User_Name : Unbounded_String;
   Cancel_After_File : Boolean := False;
   Base_Time : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));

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
      Assert (Hostkit.Metadata.Set_Permissions (Path, 8#600#), "isolated operator input restricted by test");
   end Put;

   procedure Write (Path : String; Doc : D.Document) is
   begin
      Put (Path, Jsonlib.Serializers.To_String (Doc));
   end Write;

   procedure Text (Doc : in out D.Document; Name, Value : String) is
   begin
      Doc.Set_Member (Doc.Root, Name, Doc.New_String (Value));
   end Text;

   function Legacy_Bundle_Digest (Doc : D.Document) return String is
      Binding : Unbounded_String;
   begin
      --  Frozen version-one framing: a new service renderer must never alias an installed old bundle.
      for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["deployment_identity", "root", "coordinator_identity", "coordinator_database", "config_path",
          "config_sha256", "evidence_path", "evidence_sha256", "request_path", "request_sha256",
          "policy_path", "policy_sha256", "mode", "user", "group", "coordinator_source", "coordinator_sha256",
          "identity_helper_source", "identity_helper_sha256"])
      loop
         declare
            Part : constant String := Doc.As_String (Doc.Member (Doc.Root, Name));
         begin
            Append (Binding, Part'Length'Image & ":" & Part);
         end;
      end loop;
      return GNAT.SHA256.Digest (To_String (Binding));
   end Legacy_Bundle_Digest;

   procedure Prepare is
   begin
      I.Prepare (Config_Path, Evidence_Path, Request_Path, Policy_Path, Value, Result);
   end Prepare;

   procedure Refused (Detail : String) is
   begin
      Prepare;
      Assert (Result.Kind /= Quality_Manager.Results.Success and then not I.Ready (Value)
              and then I.Fingerprint (Value) = "" and then I.Encode (Value) = "", Detail);
   end Refused;

   procedure Sign_Authority is
   begin
      if Ada.Directories.Exists (Authority_Path & ".sig") then
         Ada.Directories.Delete_File (Authority_Path & ".sig");
      end if;
      Write (Authority_Path, Authority);
      Quality_Manager.Release_Artifacts.Sign (Authority_Path, Operator_Root & "/private.key", Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "isolated simulated operator signs exact authority body: "
              & Quality_Manager.Results.Message (Result));
   end Sign_Authority;

   function Cancelled return Boolean is
     (Cancel_After_File and then Ada.Directories.Exists (To_String (Bundle) & "/bin/quality-manager"));

   function Preserved return String is
     (Hash (Root & "/quality.db") & Hash (Root & "/improve.db") & Hash (Root & "/unrelated.txt"));

   procedure Apply_Refused (Detail : String; Now : Interfaces.Unsigned_64 := Base_Time) is
      Before : constant String := Preserved;
      Coordinator_Before : constant String :=
        (if Ada.Directories.Exists (Root & "/state/coordinator.db")
         then Hash (Root & "/state/coordinator.db") else "missing");
   begin
      I.Apply (Again, Authority_Path, Now, Result);
      Assert (Result.Kind /= Quality_Manager.Results.Success, Detail);
      Assert (Preserved = Before, "authorization refusal preserves unrelated state exactly");
      Assert (Coordinator_Before = (if Ada.Directories.Exists (Root & "/state/coordinator.db")
                                   then Hash (Root & "/state/coordinator.db") else "missing"),
              "refusal cannot mutate or initialize the coordinator carrier");
      Assert (not Ada.Directories.Exists (Root & "/releases"), "refused authorization cannot begin installation");
   end Apply_Refused;
begin
   Assert (not I.Ready (Value) and then I.Fingerprint (Value) = "" and then I.Encode (Value) = "",
           "default deployment plan carries no partial intent or authority");
   for Path of Quality_Manager.CLI.Argument_Vectors.Vector' ([Root, Operator_Root]) loop
      if Ada.Directories.Exists (Path) then Ada.Directories.Delete_Tree (Path); end if;
      Ada.Directories.Create_Directory (Path);
      Assert (Hostkit.Metadata.Set_Permissions (Path, 8#700#), "isolated private root created by test");
   end loop;
   for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
     (["state", "backups", "restore-staging", "bin", "policies"])
   loop
      Ada.Directories.Create_Directory (Root & "/" & Name);
   end loop;
   Assert (Hostkit.Process.Current_User_Account (User_Id), "test obtains actual operating-system identity");
   User_Name := To_Unbounded_String (Hostkit.Metadata.User_Name_For_Id (User_Id));
   for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
     (["ada-quality", "ada-quality-summary", "improve", "model_runner", "model_runner_evidence"])
   loop
      Ada.Directories.Copy_File (Fixture_Path, Root & "/bin/" & Name);
      GNAT.OS_Lib.Set_Executable (Root & "/bin/" & Name);
   end loop;
   Put (Root & "/quality.db", "explicitly simulated AQ owner carrier");
   Put (Root & "/improve.db", "explicitly simulated Improve owner carrier");
   Ada.Directories.Copy_File (Fixture_Path, External_Helper);
   Assert (Hostkit.Metadata.Set_Permissions (External_Helper, 8#700#), "separate external helper is executable");
   Put (Root & "/unrelated.txt", "retain these unrelated exact bytes");
   Put (Root & "/policies/quality.toml", "# isolated policy");
   Put (Root & "/policies/improve.toml", "# isolated policy");
   Quality_Manager.Storage.Open (Store, Root & "/state/coordinator.db", True, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "test explicitly initializes real isolated coordinator");
   Coordinator_Id := To_Unbounded_String (Quality_Manager.Storage.Identity (Store));
   Quality_Manager.Storage.Close (Store, Result);
   declare
      Source : constant String := Quality_Manager.Release_Policy.Read_Regular_File
        ("fixtures/phase12-production-config.json");
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse (Source, Doc, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "production fixture parses");
      Doc.Set_Member (Doc.Member (Doc.Root, "deployment"), "root", Doc.New_String (Root));
      Doc.Set_Member (Doc.Member (Doc.Root, "runtime"), "quality_database", Doc.New_String (Root & "/quality.db"));
      Doc.Set_Member (Doc.Member (Doc.Root, "runtime"), "improve_state", Doc.New_String (Root & "/improve.db"));
      Write (Config_Path, Doc);
   end;
   Put (Root & "/probe-response.json",
        "{""schema_version"":1,""kind"":""improve-state-identity"",""state_schema_version"":8,"
        & """identity"":""123e4567-e89b-12d3-a456-426614174001""}");
   Evidence.Set_Root (Evidence.New_Object);
   Evidence.Insert (Evidence.Root, "schema_version", Evidence.New_Integer (1));
   Text (Evidence, "deployment_identity", "local-observe");
   Text (Evidence, "coordinator_identity", To_String (Coordinator_Id));
   Text (Evidence, "quality_identity", "123e4567-e89b-12d3-a456-426614174000");
   Text (Evidence, "improve_identity", "123e4567-e89b-12d3-a456-426614174001");
   Text (Evidence, "improve_identity_helper", External_Helper);
   Text (Evidence, "improve_identity_helper_sha256", Hash (Fixture_Path));
   declare
      Executables : constant D.Node := Evidence.New_Object;
   begin
      for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["ada_quality", "ada_quality_summary", "improve", "model_runner", "model_runner_evidence"])
      loop
         Evidence.Insert (Executables, Name, Evidence.New_String (Hash (Fixture_Path)));
      end loop;
      Evidence.Insert (Evidence.Root, "executables", Executables);
   end;
   Write (Evidence_Path, Evidence);
   Quality_Manager.Release_Artifacts.Generate_Keypair
     (Operator_Root & "/private.key", Operator_Root & "/public.key", Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "test-only isolated signing keys generated");
   Request.Set_Root (Request.New_Object);
   Request.Insert (Request.Root, "schema_version", Request.New_Integer (1));
   Text (Request, "kind", "deployment-installation-request");
   Text (Request, "mode", "daemon");
   Text (Request, "user", To_String (User_Name));
   Text (Request, "group", Hostkit.Metadata.Group_Name_For_Id
     (Hostkit.Metadata.File_Status_Of (Root).Group_Id));
   Text (Request, "coordinator_source", Fixture_Path);
   Text (Request, "coordinator_sha256", Hash (Fixture_Path));
   Text (Request, "identity_helper_source", External_Helper);
   Text (Request, "identity_helper_sha256", Hash (Fixture_Path));
   Write (Request_Path, Request);
   Policy.Set_Root (Policy.New_Object);
   Policy.Insert (Policy.Root, "schema_version", Policy.New_Integer (1));
   Text (Policy, "kind", "deployment-installation-policy");
   Text (Policy, "deployment_identity", "local-observe");
   Text (Policy, "root", Root);
   Text (Policy, "coordinator_identity", To_String (Coordinator_Id));
   Text (Policy, "evidence_sha256", Hash (Evidence_Path));
   Text (Policy, "operator_public_key", Operator_Root & "/public.key");
   Text (Policy, "operator_public_key_sha256", Hash (Operator_Root & "/public.key"));
   Policy.Insert (Policy.Root, "maximum_grant_seconds", Policy.New_Integer (600));
   Policy.Insert (Policy.Root, "activation", Policy.New_Boolean (False));
   Write (Policy_Path, Policy);
   Stable := To_Unbounded_String (Preserved & Hash (Root & "/state/coordinator.db"));
   Prepare;
   Assert (Result.Kind = Quality_Manager.Results.Success and then I.Ready (Value),
           "complete explicitly simulated owner evidence prepares a real deterministic filesystem plan: "
           & Quality_Manager.Results.Message (Result));
   Assert (Preserved & Hash (Root & "/state/coordinator.db") = To_String (Stable),
           "planning preserves every carrier and unrelated file byte");
   Assert (I.Fingerprint (Value)'Length = 64, "complete plan has full strong identity");
   Put (Plan_Path, I.Encode (Value));
   I.Load (Plan_Path, Policy_Path, Again, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success and then I.Encode (Again) = I.Encode (Value),
           "export and load retain the exact immutable plan");
   Prepare;
   Assert (I.Encode (Value) = I.Encode (Again), "identical evidence produces byte-identical plan and identity");
   declare
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse (I.Encode (Again), Doc, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "exported plan is JSON");
      Bundle := To_Unbounded_String (Doc.As_String (Doc.Member (Doc.Root, "bundle_path")));
      Assert (Doc.As_String (Doc.Member (Doc.Root, "bundle_sha256")) /= Legacy_Bundle_Digest (Doc),
              "service renderer upgrade must use a distinct bundle identity and preserve old releases");
   end;
   for Source_Text of Quality_Manager.CLI.Argument_Vectors.Vector'
     (["{}", "{""schema_version"":2}", "{""schema_version"":1,""schema_version"":1}"])
   loop
      Put (Request_Path, Source_Text);
      Refused ("missing, unsupported or duplicate request refuses without partial plan");
   end loop;
   Write (Request_Path, Request);
   Text (Request, "coordinator_sha256", [1 .. 64 => '0']);
   Write (Request_Path, Request);
   Refused ("substituted binary cannot acquire an installation plan");
   Text (Request, "coordinator_sha256", Hash (Fixture_Path));
   Write (Request_Path, Request);
   Policy.Set_Member (Policy.Root, "activation", Policy.New_Boolean (True));
   Write (Policy_Path, Policy);
   Refused ("installation policy cannot grant production activation");
   Policy.Set_Member (Policy.Root, "activation", Policy.New_Boolean (False));
   Write (Policy_Path, Policy);
   Put (Evidence_Path, "{}");
   Refused ("missing independently reviewed owner evidence cannot prepare installation");
   Write (Evidence_Path, Evidence);
   Text (Policy, "coordinator_identity", "123e4567-e89b-12d3-a456-426614174002");
   Write (Policy_Path, Policy);
   Refused ("independently selected coordinator identity mismatch refuses");
   Text (Policy, "coordinator_identity", To_String (Coordinator_Id));
   Policy.Insert (Policy.Root, "unknown", Policy.New_Boolean (True));
   Write (Policy_Path, Policy);
   Refused ("unknown independent policy field refuses");
   Assert (Policy.Remove_Member (Policy.Root, "unknown"), "unknown policy test field removed");
   Write (Policy_Path, Policy);
   Assert (Hostkit.Metadata.Set_Permissions (Policy_Path, 8#660#), "unsafe policy mode test precondition");
   Refused ("group-writable independent policy cannot select trusted authority");
   Assert (Hostkit.Metadata.Set_Permissions (Policy_Path, 8#600#), "test restores policy protection");
   Assert (Hostkit.Metadata.Set_Permissions (Root, 8#770#), "unsafe deployment root test precondition");
   Refused ("group-writable deployment root refuses without permission repair");
   Assert (Hostkit.Metadata.Set_Permissions (Root, 8#700#), "test restores isolated root protection");
   Assert (Hostkit.FS.Create_Link (Fixture_Path, Operator_Root & "/source-link"), "test creates symbolic source alias");
   Text (Request, "coordinator_source", Operator_Root & "/source-link");
   Write (Request_Path, Request);
   Refused ("source symbolic alias cannot become an installation input");
   Assert (Hostkit.FS.Delete_File (Operator_Root & "/source-link"), "test removes its symbolic alias");
   Text (Request, "coordinator_source", Fixture_Path);
   Write (Request_Path, Request);
   declare
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse (I.Encode (Again), Doc, Error);
      Text (Doc, "bundle_path", Root & "/../unrelated-bundle");
      Write (Plan_Path, Doc);
      I.Load (Plan_Path, Policy_Path, Value, Result);
      Assert (Result.Kind /= Quality_Manager.Results.Success and then not I.Ready (Value),
              "modified exported destination refuses without a partial loaded plan");
      Put (Plan_Path, I.Encode (Again));
   end;
   Apply_Refused ("missing explicit operator authority refuses");
   Authority.Set_Root (Authority.New_Object);
   Authority.Insert (Authority.Root, "schema_version", Authority.New_Integer (1));
   Text (Authority, "kind", "deployment-installation-authorization");
   Text (Authority, "purpose", "install-only");
   Text (Authority, "deployment_identity", "local-observe");
   Text (Authority, "plan_sha256", I.Fingerprint (Again));
   Text (Authority, "policy_sha256", Hash (Policy_Path));
   Authority.Insert (Authority.Root, "issued_at", Authority.New_Integer (Long_Long_Integer (Base_Time - 10)));
   Authority.Insert (Authority.Root, "expires_at", Authority.New_Integer (Long_Long_Integer (Base_Time + 100)));
   Sign_Authority;
   Apply_Refused ("expired authorization refuses", Base_Time + 100);
   Apply_Refused ("future authorization refuses", Base_Time - 11);
   Text (Authority, "purpose", "activate");
   Sign_Authority;
   Apply_Refused ("even a valid signature cannot authorize an unsupported activation purpose");
   Text (Authority, "purpose", "install-only");
   Text (Authority, "plan_sha256", [1 .. 64 => '0']);
   Sign_Authority;
   Apply_Refused ("authority for a different exact plan refuses");
   Text (Authority, "plan_sha256", I.Fingerprint (Again));
   Text (Authority, "policy_sha256", [1 .. 64 => '0']);
   Sign_Authority;
   Apply_Refused ("authority for a different independent policy refuses");
   Text (Authority, "policy_sha256", Hash (Policy_Path));
   Sign_Authority;
   Text (Authority, "deployment_identity", "different-deployment");
   Sign_Authority;
   Apply_Refused ("signed authorization for another deployment identity refuses");
   Text (Authority, "deployment_identity", "local-observe");
   Authority.Insert (Authority.Root, "activation", Authority.New_Boolean (True));
   Sign_Authority;
   Apply_Refused ("unknown signed activation field refuses");
   Assert (Authority.Remove_Member (Authority.Root, "activation"), "test removes unsupported authority field");
   Authority.Set_Member
     (Authority.Root, "expires_at", Authority.New_Integer (Long_Long_Integer (Base_Time + 601)));
   Sign_Authority;
   Apply_Refused ("signed grant exceeding independent maximum lifetime refuses");
   Authority.Set_Member
     (Authority.Root, "expires_at", Authority.New_Integer (Long_Long_Integer (Base_Time + 100)));
   Sign_Authority;
   Quality_Manager.Release_Artifacts.Generate_Keypair
     (Operator_Root & "/other-private.key", Operator_Root & "/other-public.key", Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "independent wrong-key test setup");
   Ada.Directories.Delete_File (Authority_Path & ".sig");
   Quality_Manager.Release_Artifacts.Sign (Authority_Path, Operator_Root & "/other-private.key", Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "wrong authority is cryptographically well formed");
   Apply_Refused ("a signature by a self-selected independent key never grants installation");
   Sign_Authority;
   Ada.Directories.Rename (Root & "/state/coordinator.db", Root & "/state/coordinator-held.db");
   Apply_Refused ("a missing coordinator carrier is never initialized by authorized installation");
   Assert (not Ada.Directories.Exists (Root & "/state/coordinator.db"), "application cannot recreate missing state");
   Ada.Directories.Rename (Root & "/state/coordinator-held.db", Root & "/state/coordinator.db");
   declare
      Generation : Interfaces.Unsigned_64 := 0;
      Resource : constant String := "deployment-installation:" & GNAT.SHA256.Digest (Root);
   begin
      Quality_Manager.Storage.Open (Store, Root & "/state/coordinator.db", True, Result, Require_Existing => True);
      Assert (Result.Kind = Quality_Manager.Results.Success, "lease contention test opens existing coordinator");
      Quality_Manager.Storage.Acquire_Exclusive_Lease
        (Store, Resource, "different-live-operator", Base_Time, Base_Time + 50, Generation, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "independent live owner holds deployment lease");
      Quality_Manager.Storage.Close (Store, Result);
      Apply_Refused ("concurrent different live lease owner refuses before filesystem publication");
      Quality_Manager.Storage.Open (Store, Root & "/state/coordinator.db", True, Result, Require_Existing => True);
      Quality_Manager.Storage.Release_Lease (Store, Resource, "different-live-operator", Generation, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "isolated competing owner explicitly releases lease");
      Quality_Manager.Storage.Close (Store, Result);
   end;
   Stable := To_Unbounded_String (Preserved);
   Cancel_After_File := True;
   I.Apply (Again, Authority_Path, Base_Time + 0, Result, Cancelled'Unrestricted_Access);
   Assert (Result.Kind /= Quality_Manager.Results.Success
           and then Ada.Directories.Exists (To_String (Bundle) & "/bin/quality-manager"),
           "cooperative interruption retains exact published file and durable intent for recovery: "
           & Quality_Manager.Results.Message (Result));
   Cancel_After_File := False;
   I.Apply (Again, Authority_Path, Base_Time + 1, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success,
           "authorized exact plan resumes and adopts interrupted file publication: "
           & Quality_Manager.Results.Message (Result));
   declare
      Service : constant String := Quality_Manager.Release_Policy.Read_Regular_File
        (To_String (Bundle) & "/systemd/quality-manager.service");
   begin
      Assert (Ada.Strings.Fixed.Index (Service, "ExecStartPre=" & To_String (Bundle) & "/bin/quality-manager") > 0
              and then Ada.Strings.Fixed.Index (Service, " doctor --deployment-evidence " & Evidence_Path) > 0,
              "service startup and recovery require independently reviewed read-only owner inspection");
      Assert (Ada.Strings.Fixed.Index (Service, "Restart=on-failure") > 0
              and then Ada.Strings.Fixed.Index (Service, "RestartSec=5") > 0
              and then Ada.Strings.Fixed.Index (Service, "StartLimitBurst=3") > 0,
              "daemon service recovery must use bounded native manager restart and backoff");
      Assert (Ada.Strings.Fixed.Index (Service, "PrivateTmp=true") > 0
              and then Ada.Strings.Fixed.Index (Service, "BindPaths=" & Root) > 0
              and then Ada.Strings.Fixed.Index (Service, "BindReadOnlyPaths=" & Evidence_Path) > 0,
              "service namespace preserves hardening and visibility of exact deployment evidence");
      Assert (Ada.Strings.Fixed.Index (Service, "BindReadOnlyPaths=" & External_Helper) > 0,
              "service namespace must retain the separately selected external identity helper");
   end;
   Assert (Hash (To_String (Bundle) & "/bin/quality-manager") = Hash (Fixture_Path)
           and then Hash (To_String (Bundle) & "/bin/qm_improve_state_identity") = Hash (Fixture_Path)
           and then Hash (To_String (Bundle) & "/config/production.json") = Hash (Config_Path),
           "actual isolated filesystem application installs exactly the signed source bytes");
   I.Apply (Again, Authority_Path, Base_Time + 2, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success,
           "identical authorized replay adopts durable committed outcome");
   Assert (Preserved = To_String (Stable), "application, cancellation and replay preserve unrelated owner bytes");
   Assert (not Ada.Directories.Exists (Root & "/active"),
           "installation never switches active release or starts services");
   Put (To_String (Bundle) & "/bin/quality-manager", "unrelated substituted existing content");
   I.Apply (Again, Authority_Path, Base_Time + 3, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success, "replay detects changed committed external identity");
   Assert (Hash (To_String (Bundle) & "/bin/quality-manager") =
           GNAT.SHA256.Digest ("unrelated substituted existing content"), "conflict never overwrites unrelated bytes");
   Text (Request, "mode", "timer");
   Write (Request_Path, Request);
   Prepare;
   Assert (Result.Kind = Quality_Manager.Results.Success and then I.Ready (Value),
           "timer request has its own deterministic bounded plan");
   Put (Plan_Path, I.Encode (Value));
   I.Load (Plan_Path, Policy_Path, Again, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "timer plan exports and loads exactly");
   Text (Authority, "plan_sha256", I.Fingerprint (Again));
   Sign_Authority;
   I.Apply (Again, Authority_Path, Base_Time + 4, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "explicitly authorized timer bundle installs");
   declare
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse (I.Encode (Again), Doc, Error);
      Bundle := To_Unbounded_String (Doc.As_String (Doc.Member (Doc.Root, "bundle_path")));
      Assert (Ada.Directories.Exists (To_String (Bundle) & "/systemd/quality-manager.timer"),
              "timer installation publishes its matching service and schedule without enabling either");
   end;
   Assert (Preserved = To_String (Stable), "second independent bundle preserves all unrelated carrier bytes");
   for Mode of Quality_Manager.CLI.Argument_Vectors.Vector' (["user-daemon", "user-timer"]) loop
      Text (Request, "mode", Mode);
      Write (Request_Path, Request);
      Prepare;
      Assert (Result.Kind = Quality_Manager.Results.Success and then I.Ready (Value),
              "explicit user-service mode must retain the authenticated current account without setgroups");
      Put (Plan_Path, I.Encode (Value));
      I.Load (Plan_Path, Policy_Path, Again, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "user-service intent exports and loads exactly");
      Text (Authority, "plan_sha256", I.Fingerprint (Again));
      Sign_Authority;
      I.Apply (Again, Authority_Path, Base_Time + 5, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "authorized user-service bundle installs only files");
      declare
         Error : Jsonlib.Errors.Error_Info;
      begin
         Jsonlib.Parsers.Parse (I.Encode (Again), Doc, Error);
         Bundle := To_Unbounded_String (Doc.As_String (Doc.Member (Doc.Root, "bundle_path")));
         declare
            Service : constant String := Quality_Manager.Release_Policy.Read_Regular_File
              (To_String (Bundle) & "/systemd/quality-manager.service");
         begin
            Assert (Ada.Strings.Fixed.Index (Service, ASCII.LF & "User=") = 0
                    and then Ada.Strings.Fixed.Index (Service, ASCII.LF & "Group=") = 0
                    and then Ada.Strings.Fixed.Index (Service, "PrivateUsers=true") > 0
                    and then Ada.Strings.Fixed.Index (Service, "PrivateTmp=true") > 0,
                    "user manager inherits the caller identity and retains explicit namespace hardening");
            Assert (Ada.Directories.Exists (To_String (Bundle) & "/systemd/quality-manager.timer") =
                      (Mode = "user-timer"), "only the explicitly selected user timer publishes a timer unit");
         end;
      end;
   end loop;
   declare
      Error : Jsonlib.Errors.Error_Info;
      Folder : constant String := Root & "/state/supervision";
      function Pin return String is
        (GNAT.SHA256.Digest (Hash (Config_Path) & Hash (Evidence_Path) & Hash (Policy_Path)));
      procedure Tick (Binding : String) is
      begin
         Quality_Manager.Maintenance.Service.Tick (Config_Path, Evidence_Path, Policy_Path, Binding, Result);
      end Tick;
   begin
      Ada.Directories.Create_Directory (Folder);
      Tick (Pin);
      Assert (Result.Kind /= Quality_Manager.Results.Success, "observe configuration cannot run supervised");
      Jsonlib.Parsers.Parse (Quality_Manager.Release_Policy.Read_Regular_File (Config_Path), Doc, Error);
      Doc.Set_Member (Doc.Member (Doc.Root, "onboarding"), "global_mode", Doc.New_String ("supervised"));
      Write (Config_Path, Doc);
      Text (Request, "mode", "user-daemon");
      Write (Request_Path, Request);
      Refused ("supervised daemon cannot fall back to dry maintenance");
      Text (Request, "mode", "user-timer");
      Write (Request_Path, Request);
      Prepare;
      Assert (Result.Kind = Quality_Manager.Results.Success, "prepare supervised user timer");
      Text (Authority, "plan_sha256", I.Fingerprint (Value));
      Sign_Authority;
      I.Apply (Value, Authority_Path, Base_Time + 6, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "install supervised timer");
      Jsonlib.Parsers.Parse (I.Encode (Value), Doc, Error);
      declare
         Path : constant String := Doc.As_String (Doc.Member (Doc.Root, "bundle_path"));
         Unit : constant String := Quality_Manager.Release_Policy.Read_Regular_File
           (Path & "/systemd/quality-manager.service");
      begin
         Assert (Ada.Strings.Fixed.Index (Unit, "maintenance --supervised " & Pin
                   & " --deployment-evidence " & Evidence_Path & " --deployment-policy " & Policy_Path) > 0,
                 "installed service binds all supervised inputs");
      end;
      Tick (Hash (Config_Path));
      Assert (Result.Kind /= Quality_Manager.Results.Success, "wrong input pin refused");
      Tick (Pin);
      Assert (Result.Kind = Quality_Manager.Results.Success, "empty supervised queue is idle");
      declare
         package Env renames Ada.Environment_Variables;
         Key : constant String := "INVOCATION_ID";
         Present : constant Boolean := Env.Exists (Key);
         Prior : constant String := Env.Value (Key, "");
         procedure Restore is
         begin
            if Present then Env.Set (Key, Prior); else Env.Clear (Key); end if;
         end Restore;
      begin
         Env.Set (Key, [1 .. 32 => 'b']);
         Tick (Pin);
         Assert (Result.Kind = Quality_Manager.Results.Success
                 and then Ada.Directories.Exists (Root & "/state/coordinator.pulse"), "service checkpoint");
         Put (Folder & "/grant", "unsigned");
         Tick (Pin);
         Assert (Result.Kind /= Quality_Manager.Results.Success, "unsigned pending grant rejected");
         Ada.Directories.Delete_File (Folder & "/grant");
         Restore;
      exception
         when others =>
            Restore;
            raise;
      end;
      Put (Folder & "/request.json", "{}");
      Tick (Pin);
      Assert (Result.Kind /= Quality_Manager.Results.Success
              and then not Ada.Directories.Exists (Root & "/state/supervisor.db"),
              "invalid request refused before writing");
      declare
         package M renames Quality_Manager.Maintenance.Supervised;
         package H renames Quality_Manager.Health;
         Job : M.Request;
         Input, Sample : D.Document;
         Correct : Unbounded_String;
         Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
           (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
         procedure Set (Name : String; Field : Unbounded_String) is
         begin
            Text (Input, Name, To_String (Field));
         end Set;
         procedure Numeric (Target : in out D.Document; Name : String; Number : Interfaces.Unsigned_64) is
         begin
            Target.Set_Member (Target.Root, Name, Target.New_Integer (Long_Long_Integer (Number)));
         end Numeric;
         procedure Signed (Name, Data : String) is
         begin
            Quality_Manager.Release_Artifacts.Write_Signed
              (Folder & "/" & Name, Operator_Root & "/private.key", Hash (Operator_Root & "/public.key"),
               Data, Result);
            Assert (Result.Kind = Quality_Manager.Results.Success, "sign isolated service fixture");
         end Signed;
      begin
         Job.Project := (To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000"), 1,
                         To_Unbounded_String (Root));
         Job.Native_Id := To_Unbounded_String ("unregistered");
         Job.Coordinator := Coordinator_Id;
         Job.Deployment_Id := To_Unbounded_String ("local-observe");
         Job.Config_SHA256 := To_Unbounded_String (Hash (Config_Path));
         Job.Inspection := To_Unbounded_String (Doc.As_String (Doc.Member (Doc.Root, "inspection_sha256")));
         Job.Policy_SHA256 := To_Unbounded_String (GNAT.SHA256.Digest ("effective"));
         Job.Source := To_Unbounded_String ("source");
         Job.Policy := To_Unbounded_String ("owner");
         Job.Toolchain := To_Unbounded_String ("toolchain");
         Job.Revision := 1;
         Job.Issued := Now;
         Job.Expires := Now + 300;
         Input.Set_Root (Input.New_Object);
         Numeric (Input, "schema_version", 1);
         Text (Input, "kind", "supervised-request");
         Text (Input, "action", "assess-and-plan");
         Set ("database", Job.Project.Quality_Database_Id);
         Numeric (Input, "project", 1);
         Set ("path", Job.Project.Canonical_Path);
         Set ("native", Job.Native_Id);
         Set ("coordinator", Job.Coordinator);
         Set ("deployment", Job.Deployment_Id);
         Set ("config_sha256", Job.Config_SHA256);
         Set ("inspection", Job.Inspection);
         Set ("effective_policy", Job.Policy_SHA256);
         Set ("source", Job.Source);
         Set ("policy", Job.Policy);
         Set ("toolchain", Job.Toolchain);
         Numeric (Input, "revision", 1);
         Numeric (Input, "issued", Job.Issued);
         Numeric (Input, "expires", Job.Expires);
         Correct := To_Unbounded_String (Jsonlib.Serializers.To_String (Input));
         Text (Input, "action", "resume-planning");
         Write (Folder & "/request.json", Input);
         Tick (Pin);
         Assert (Result.Kind = Quality_Manager.Results.Integrity_Error, "resume requires work and generation");
         Text (Input, "work", GNAT.SHA256.Digest ("measured"));
         Numeric (Input, "generation", 0);
         Write (Folder & "/request.json", Input);
         Tick (Pin);
         Assert (Result.Kind = Quality_Manager.Results.Integrity_Error, "resume refuses zero generation");
         Text (Input, "action", "execute-approved");
         Text (Input, "model", GNAT.SHA256.Digest ("model"));
         Text (Input, "work_id", "work");
         Numeric (Input, "generation", 1);
         Write (Folder & "/request.json", Input);
         Tick (Pin);
         Assert (Result.Kind = Quality_Manager.Results.Integrity_Error,
                 "timer refuses execution requests before dispatch");
         Put (Folder & "/request.json", To_String (Correct));
         Signed ("grant", M.Document (Job));
         Tick (Pin);
         Assert (Result.Kind /= Quality_Manager.Results.Success
                 and then not Ada.Directories.Exists (Root & "/state/supervisor.db"),
                 "signed request alone cannot authorize scheduling");
         Sample.Set_Root (Sample.New_Object);
         Numeric (Sample, "schema_version", 1);
         Text (Sample, "kind", "supervised-observations");
         Text (Sample, "job", GNAT.SHA256.Digest (M.Document (Job)));
         Text (Sample, "root", Root);
         Numeric (Sample, "observed", Now);
         Numeric (Sample, "workers", 1);
         Numeric (Sample, "scratch", 1024);
         Numeric (Sample, "memory", 64 * 1024 ** 3);
         Numeric (Sample, "disk", 64 * 1024 ** 3);
         Numeric (Sample, "cpu", 10);
         Numeric (Sample, "processors", 8);
         for Part in H.Component loop
            Text (Sample, Part'Image, GNAT.SHA256.Digest (Part'Image));
            Text (Sample, Part'Image & "_state", "available");
         end loop;
         Signed ("observations.json", Jsonlib.Serializers.To_String (Sample));
         Tick (Pin);
         Assert (Result.Kind = Quality_Manager.Results.Not_Found
                 and then Ada.Directories.Exists (Root & "/state/supervisor.db"),
                 "authenticated job reaches project admission and refuses missing registration: "
                 & Quality_Manager.Results.Message (Result));
         Text (Sample, "job", GNAT.SHA256.Digest ("other"));
         Write (Folder & "/observations.json", Sample);
         Tick (Pin);
         Assert (Result.Kind = Quality_Manager.Results.Integrity_Error, "substitute live supervisor data refused");
         declare
            package S renames Quality_Manager.Storage;
            Cycle : S.Stored_Entity;
         begin
            Job.Issued := Now - 301;
            Job.Expires := Now - 1;
            Jsonlib.Parsers.Parse (To_String (Correct), Input, Error);
            Numeric (Input, "issued", Job.Issued);
            Numeric (Input, "expires", Job.Expires);
            Write (Folder & "/request.json", Input);
            Write (Folder & "/intent.json", Input);
            Text (Sample, "job", GNAT.SHA256.Digest (M.Document (Job)));
            Numeric (Sample, "observed", Now - 2);
            Ada.Directories.Delete_File (Folder & "/grant");
            Ada.Directories.Delete_File (Folder & "/grant.sig");
            Ada.Directories.Delete_File (Folder & "/observations.json");
            Ada.Directories.Delete_File (Folder & "/observations.json.sig");
            Signed ("grant", M.Document (Job));
            Signed ("observations.json", Jsonlib.Serializers.To_String (Sample));
            Tick (Pin);
            Assert (Result.Kind /= Quality_Manager.Results.Success, "unknown expired job is refused");
            Cycle.Kind := S.Cycle_Record;
            Cycle.Payload := To_Unbounded_String ("fixture");
            Cycle.Generation := 1;
            Cycle.Entity_Key := To_Unbounded_String ("cycle:" & GNAT.SHA256.Digest (M.Document (Job)));
            Cycle.State := To_Unbounded_String ("QUEUED");
            S.Open (Store, Root & "/state/coordinator.db", True, Result, Require_Existing => True);
            S.Put_Current (Store, Cycle, Result);
            Assert (Result.Kind = Quality_Manager.Results.Success,
                    "record pending cycle " & Quality_Manager.Results.Message (Result));
            S.Close (Store, Result);
            Tick (Pin);
            Assert (Result.Kind /= Quality_Manager.Results.Success, "pending expired job is refused");
            S.Open (Store, Root & "/state/coordinator.db", True, Result, Require_Existing => True);
            S.Complete_Cycle (Store, To_String (Cycle.Entity_Key), Quality_Manager.Model.Queued,
                              "event:fixture-completed", "test completion", "fixture", Result);
            Assert (Result.Kind = Quality_Manager.Results.Success, "complete test cycle");
            S.Close (Store, Result);
            Tick (Pin);
            Assert (Result.Kind = Quality_Manager.Results.Success and then
                    Quality_Manager.Results.Message (Result) = "signed assessment cycle already completed",
                    "an expired signed terminal cycle is acknowledged without dispatch");
         end;
         Text (Sample, "job", GNAT.SHA256.Digest ("other"));
         Write (Folder & "/observations.json", Sample);
         Tick (Pin);
         Assert (Result.Kind = Quality_Manager.Results.Integrity_Error, "substitute supervisor data refused");
      end;
   end;
   Assert (Preserved = To_String (Stable), "all user-service modes preserve unrelated owner bytes");
   Ada.Directories.Delete_Tree (Root);
   Ada.Directories.Delete_Tree (Operator_Root);
end Test_Deployment_Installation;
