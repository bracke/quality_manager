separate (Quality_Manager_Test_Suite)
procedure Test_Deployment_Inspection (Item : in out Fixture) is
   pragma Unreferenced (Item);
   use type Hostkit.FS.Entry_Kind;
   Root : constant String := "/tmp/qm-phase12-deployment-inspection";
   Fixture_Path : constant String := Ada.Directories.Current_Directory & "/bin/qm_adapter_fixture";
   Settings : Quality_Manager.Config.Settings;
   Expected : Quality_Manager.Deployment.Expectations;
   Value : Quality_Manager.Deployment.Observation;
   Result : Quality_Manager.Results.Operation_Result;
   Store : Quality_Manager.Storage.Store;
   type Probe_Mode is (Normal, Wrong_Identity, Failed, Policy_Drift);
   Mode : Probe_Mode := Normal;
   Snapshot : Unbounded_String;


   function File_SHA256 (Path : String) return String is
      File : Ada.Streams.Stream_IO.File_Type;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. 65_536);
      Last : Ada.Streams.Stream_Element_Offset;
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
   begin
      Ada.Streams.Stream_IO.Open (File, Ada.Streams.Stream_IO.In_File, Path);
      while not Ada.Streams.Stream_IO.End_Of_File (File) loop
         Ada.Streams.Stream_IO.Read (File, Buffer, Last);
         GNAT.SHA256.Update (Hash, Buffer (1 .. Last));
      end loop;
      Ada.Streams.Stream_IO.Close (File);
      return GNAT.SHA256.Digest (Hash);
   end File_SHA256;

   procedure Put (Path, Text : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Text);
      Ada.Text_IO.Close (File);
   end Put;

   procedure Simulated_Improve_Identity
     (Path : String; Identity : out Unbounded_String; Result : out Quality_Manager.Results.Operation_Result) is
   begin
      Assert (Path = Root & "/improve.db", "owner probe receives the exact configured state path");
      Identity := To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174001");
      Result := Quality_Manager.Results.Make_Result (Quality_Manager.Results.Success);
      case Mode is
         when Normal => null;
         when Wrong_Identity => Identity := To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174002");
         when Failed => Result := Quality_Manager.Results.Make_Result (Quality_Manager.Results.Incompatible_Contract);
         when Policy_Drift => Put (Root & "/quality.toml", "# changed while owner probe executes");
      end case;
   end Simulated_Improve_Identity;

   procedure Inspect is
   begin
      Quality_Manager.Deployment.Inspect
        (Settings, Expected, Value, Result, Simulated_Improve_Identity'Unrestricted_Access);
   end Inspect;

   procedure Refused (Detail : String) is
   begin
      Inspect;
      Assert (Result.Kind /= Quality_Manager.Results.Success
              and then not Quality_Manager.Deployment.Accepted (Value)
              and then Quality_Manager.Deployment.Fingerprint (Value) = "", Detail);
   end Refused;
   function State_SHA256 return String is
     (File_SHA256 (Root & "/coordinator.db") & File_SHA256 (Root & "/quality.db")
      & File_SHA256 (Root & "/improve.db"));
begin
   if Hostkit.FS.Kind_Of (Root & "/fifo") = Hostkit.FS.Special_File_Entry then
      Assert (Hostkit.FS.Delete_File (Root & "/fifo"), "previous isolated FIFO cleanup");
   end if;
   if Ada.Directories.Exists (Root) then Ada.Directories.Delete_Tree (Root); end if;
   Ada.Directories.Create_Path (Root & "/state");
   Ada.Directories.Create_Path (Root & "/backups");
   Ada.Directories.Create_Path (Root & "/staging");
   Quality_Manager.Config.Load ("fixtures/phase12-production-config.json", True, Settings, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "complete settings fixture loads");
   Settings.Production.Root := To_Unbounded_String (Root);
   Settings.Production.State_Directory := To_Unbounded_String (Root & "/state");
   Settings.Production.Backup_Directory := To_Unbounded_String (Root & "/backups");
   Settings.Production.Restore_Staging := To_Unbounded_String (Root & "/staging");
   Settings.Coordinator_Database := To_Unbounded_String (Root & "/coordinator.db");
   Settings.Quality_Database := To_Unbounded_String (Root & "/quality.db");
   Settings.Improve_State := To_Unbounded_String (Root & "/improve.db");
   Settings.Quality_Policy := To_Unbounded_String (Root & "/quality.toml");
   Settings.Improve_Config := To_Unbounded_String (Root & "/improve.toml");
   for Role in Quality_Manager.Deployment.Tool_Role loop
      Expected.Executable_SHA256 (Role) := To_Unbounded_String
        (File_SHA256 (Fixture_Path));
   end loop;
   Settings.Ada_Quality_Executable := To_Unbounded_String (Fixture_Path);
   Settings.Ada_Quality_Summary_Executable := To_Unbounded_String (Fixture_Path);
   Settings.Improve_Executable := To_Unbounded_String (Fixture_Path);
   Settings.Model_Runner_Executable := To_Unbounded_String (Fixture_Path);
   Settings.Model_Runner_Evidence_Executable := To_Unbounded_String (Fixture_Path);
   Put (Root & "/quality.db", "explicitly simulated AQ CLI carrier");
   Put (Root & "/improve.db", "explicitly simulated owner identity carrier");
   Put (Root & "/quality.toml", "# isolated policy");
   Put (Root & "/improve.toml", "# isolated policy");
   Quality_Manager.Storage.Open (Store, Root & "/coordinator.db", True, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "real isolated coordinator state initialized by test only");
   Expected.Coordinator_Identity := To_Unbounded_String (Quality_Manager.Storage.Identity (Store));
   Quality_Manager.Storage.Close (Store, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "test store closes");
   Expected.Deployment_Identity := To_Unbounded_String ("local-observe");
   Expected.Quality_Identity := To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000");
   Expected.Improve_Identity := To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174001");
   Snapshot := To_Unbounded_String (State_SHA256);
   Inspect;
   Assert (Result.Kind = Quality_Manager.Results.Success and then Quality_Manager.Deployment.Accepted (Value),
           "complete supported isolated environment passes inspection: " & Quality_Manager.Results.Message (Result));
   Assert (Quality_Manager.Deployment.Fingerprint (Value)'Length = 64,
           "accepted environment has a strong source and evidence binding");
   for Project in 3 .. 4 loop
      Quality_Manager.Deployment.Inspect
        (Settings, Expected, Value, Result, Simulated_Improve_Identity'Unrestricted_Access, Status_Project => Project);
      Assert (Quality_Manager.Deployment.Accepted (Value) = (Project = 3)
              and then (Result.Kind = Quality_Manager.Results.Success) = (Project = 3),
              "repair probe requires the exact selected project");
   end loop;
   Assert (State_SHA256 = To_String (Snapshot), "accepted inspection preserves every database byte");
   for Selected in Probe_Mode range Wrong_Identity .. Policy_Drift loop
      Mode := Selected;
      Refused ("wrong owner identity, unsupported probe and mid-inspection policy drift refuse");
      Mode := Normal;
      Put (Root & "/quality.toml", "# isolated policy");
   end loop;
   for Role in Quality_Manager.Deployment.Tool_Role loop
      declare
         Saved : constant Unbounded_String := Expected.Executable_SHA256 (Role);
      begin
         Expected.Executable_SHA256 (Role) := Null_Unbounded_String;
         Refused ("every executable role requires independently selected evidence");
         Expected.Executable_SHA256 (Role) := To_Unbounded_String ([1 .. 64 => 'F']);
         Refused ("malformed digest for every executable role refuses");
         Expected.Executable_SHA256 (Role) := To_Unbounded_String ([1 .. 64 => '0']);
         Refused ("mismatched digest for every executable role refuses");
         Expected.Executable_SHA256 (Role) := Saved;
      end;
   end loop;
   Settings.Production.Validated := False;
   Refused ("unvalidated settings cannot qualify deployment");
   Settings.Production.Validated := True;
   declare
      Saved : constant Unbounded_String := Settings.Production.Root;
   begin
      Settings.Production.Root := To_Unbounded_String (Root & "/missing");
      Refused ("missing Production.Root refuses without creation");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing inspection input is never created");
      Settings.Production.Root := Saved;
   end;
   declare
      Saved : constant Unbounded_String := Settings.Production.State_Directory;
   begin
      Settings.Production.State_Directory := To_Unbounded_String (Root & "/missing");
      Refused ("missing Production.State_Directory refuses without creation");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing inspection input is never created");
      Settings.Production.State_Directory := Saved;
   end;
   declare
      Saved : constant Unbounded_String := Settings.Production.Backup_Directory;
   begin
      Settings.Production.Backup_Directory := To_Unbounded_String (Root & "/missing");
      Refused ("missing Production.Backup_Directory refuses without creation");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing inspection input is never created");
      Settings.Production.Backup_Directory := Saved;
   end;
   declare
      Saved : constant Unbounded_String := Settings.Production.Restore_Staging;
   begin
      Settings.Production.Restore_Staging := To_Unbounded_String (Root & "/missing");
      Refused ("missing Production.Restore_Staging refuses without creation");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing inspection input is never created");
      Settings.Production.Restore_Staging := Saved;
   end;
   declare
      Saved : constant Unbounded_String := Settings.Coordinator_Database;
   begin
      Settings.Coordinator_Database := To_Unbounded_String (Root & "/missing");
      Refused ("missing Coordinator_Database refuses without creation");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing inspection input is never created");
      Settings.Coordinator_Database := Saved;
   end;
   declare
      Saved : constant Unbounded_String := Settings.Quality_Database;
   begin
      Settings.Quality_Database := To_Unbounded_String (Root & "/missing");
      Refused ("missing Quality_Database refuses without creation");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing inspection input is never created");
      Settings.Quality_Database := Saved;
   end;
   declare
      Saved : constant Unbounded_String := Settings.Improve_State;
   begin
      Settings.Improve_State := To_Unbounded_String (Root & "/missing");
      Refused ("missing Improve_State refuses without creation");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing inspection input is never created");
      Settings.Improve_State := Saved;
   end;
   declare
      Saved : constant Unbounded_String := Settings.Quality_Policy;
   begin
      Settings.Quality_Policy := To_Unbounded_String (Root & "/missing");
      Refused ("missing Quality_Policy refuses without creation");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing inspection input is never created");
      Settings.Quality_Policy := Saved;
   end;
   declare
      Saved : constant Unbounded_String := Settings.Improve_Config;
   begin
      Settings.Improve_Config := To_Unbounded_String (Root & "/missing");
      Refused ("missing Improve_Config refuses without creation");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing inspection input is never created");
      Settings.Improve_Config := Saved;
   end;
   GNAT.OS_Lib.Set_Read_Only (Root & "/quality.db");
   Assert (not Hostkit.FS.Is_Owner_Writable (Root & "/quality.db"), "permission refusal test precondition");
   Refused ("required operational carrier lacking owner write permission refuses");
   Assert (not Hostkit.FS.Is_Owner_Writable (Root & "/quality.db"), "refusal never repairs permissions");
   GNAT.OS_Lib.Set_Writable (Root & "/quality.db");
   Assert (State_SHA256 = To_String (Snapshot), "all refusal cases preserve database bytes");
   declare
      Doc : Jsonlib.Documents.Document;
      Root_Node : constant Jsonlib.Documents.Node := Doc.New_Object;
      Executables : constant Jsonlib.Documents.Node := Doc.New_Object;
      Stable : Unbounded_String;
      Reply : constant String :=
        "{""schema_version"":1,""kind"":""improve-state-identity"",""state_schema_version"":8,"
        & """identity"":""123e4567-e89b-12d3-a456-426614174001""}";
      procedure Check_Evidence (Accepted : Boolean; Detail : String) is
      begin
         Put (Root & "/evidence.json", Jsonlib.Serializers.To_String (Doc));
         Quality_Manager.Deployment.Evidence.Inspect (Settings, Root & "/evidence.json", Value, Result);
         Assert ((Result.Kind = Quality_Manager.Results.Success) = Accepted
                 and then Quality_Manager.Deployment.Accepted (Value) = Accepted, Detail);
         if not Accepted then
            Assert (Quality_Manager.Deployment.Fingerprint (Value) = "", "no partial evidence fingerprint");
         end if;
      end Check_Evidence;
   begin
      Doc.Insert (Root_Node, "schema_version", Doc.New_Integer (1));
      Doc.Insert (Root_Node, "deployment_identity", Doc.New_String (To_String (Expected.Deployment_Identity)));
      Doc.Insert (Root_Node, "coordinator_identity", Doc.New_String (To_String (Expected.Coordinator_Identity)));
      Doc.Insert (Root_Node, "quality_identity", Doc.New_String (To_String (Expected.Quality_Identity)));
      Doc.Insert (Root_Node, "improve_identity", Doc.New_String (To_String (Expected.Improve_Identity)));
      Doc.Insert (Root_Node, "improve_identity_helper", Doc.New_String (Fixture_Path));
      Doc.Insert (Root_Node, "improve_identity_helper_sha256", Doc.New_String (File_SHA256 (Fixture_Path)));
      for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["ada_quality", "ada_quality_summary", "improve", "model_runner", "model_runner_evidence"])
      loop
         Doc.Insert (Executables, Name, Doc.New_String (File_SHA256 (Fixture_Path)));
      end loop;
      Doc.Insert (Root_Node, "executables", Executables);
      Doc.Set_Root (Root_Node);
      Put (Root & "/probe-response.json", Reply);
      Check_Evidence (True, "complete explicitly simulated evidence contract accepts");
      Stable := To_Unbounded_String (Quality_Manager.Deployment.Fingerprint (Value));
      Check_Evidence (True, "repeated unchanged inspection accepts");
      Assert (Quality_Manager.Deployment.Fingerprint (Value) = To_String (Stable), "deterministic evidence binding");
      for Response of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["{}", "{""schema_version"":2,""kind"":""improve-state-identity""}",
          "{""schema_version"":1,""kind"":""other""}",
          "{""schema_version"":1,""kind"":""improve-state-identity"",""state_schema_version"":99,"
          & """identity"":""123e4567-e89b-12d3-a456-426614174001""}",
          "{""schema_version"":1,""kind"":""improve-state-identity"",""state_schema_version"":8,"
          & """identity"":""invalid""}",
          "{""schema_version"":1,""kind"":""improve-state-identity"",""state_schema_version"":8,"
          & """identity"":""123e4567-e89b-12d3-a456-426614174002""}", "{malformed"])
      loop
         Put (Root & "/probe-response.json", Response);
         Check_Evidence (False, "missing, wrong-version, wrong-kind, malformed or substituted owner reply refuses");
      end loop;
      Put (Root & "/probe-response.json", Reply);
      Doc.Set_Member (Root_Node, "improve_identity_helper_sha256", Doc.New_String ([1 .. 64 => '0']));
      Check_Evidence (False, "helper executable substitution refuses before execution");
      Doc.Set_Member (Root_Node, "improve_identity_helper_sha256", Doc.New_String (File_SHA256 (Fixture_Path)));
      Doc.Set_Member (Root_Node, "coordinator_identity", Doc.New_String ("00000000-0000-0000-0000-000000000000"));
      Check_Evidence (False, "nil expected persistent UUID refuses");
      Doc.Set_Member (Root_Node, "coordinator_identity", Doc.New_String (To_String (Expected.Coordinator_Identity)));
      Doc.Insert (Root_Node, "unexpected", Doc.New_Boolean (True));
      Check_Evidence (False, "unknown expectation fields refuse");
      Assert (State_SHA256 = To_String (Snapshot), "all evidence parsing and probes preserve state");
   end;
   Expected.Deployment_Identity := To_Unbounded_String ("other-installation");
   Refused ("deployment identity mismatch clears the entire observation");
   Expected.Deployment_Identity := To_Unbounded_String ("local-observe");
   Expected.Quality_Identity := To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174002");
   Refused ("AQ identity substitution refuses");
   Expected.Quality_Identity := To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000");
   Expected.Improve_Identity := Null_Unbounded_String;
   Refused ("missing owner identity evidence refuses");
   Expected.Improve_Identity := To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174001");
   Expected.Coordinator_Identity := To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174002");
   Refused ("coordinator database substitution refuses");
   Quality_Manager.Storage.Open (Store, Root & "/coordinator.db", False, Result);
   Expected.Coordinator_Identity := To_Unbounded_String (Quality_Manager.Storage.Identity (Store));
   Quality_Manager.Storage.Close (Store, Result);
   Settings.Production.Backup_Directory := Settings.Production.State_Directory;
   Refused ("canonical state and backup alias refuses");
   Settings.Production.Backup_Directory := To_Unbounded_String (Root & "/backups");
   Assert (Hostkit.FS.Create_Link (Root & "/state", Root & "/state-alias"), "isolated symbolic alias created");
   Settings.Production.Restore_Staging := To_Unbounded_String (Root & "/state-alias");
   Refused ("symbolic restoration and state alias refuses");
   Assert (Hostkit.FS.Delete_Link (Root & "/state-alias"), "remove only the test alias before tree cleanup");
   Settings.Production.Restore_Staging := To_Unbounded_String (Root & "/staging");
   Assert (Hostkit.FS.Create_Hard_Link (Root & "/quality.db", Root & "/quality-alias.db"),
           "isolated hard link created");
   Settings.Improve_State := To_Unbounded_String (Root & "/quality-alias.db");
   Refused ("hard-linked owner carriers refuse even with distinct canonical path names");
   Settings.Improve_State := To_Unbounded_String (Root & "/improve.db");
   Assert (Hostkit.FS.Create_FIFO (Root & "/fifo", 8#600#), "isolated special-file input created");
   Settings.Quality_Policy := To_Unbounded_String (Root & "/fifo");
   Refused ("special file cannot become a policy or block a bounded inspection");
   Settings.Quality_Policy := To_Unbounded_String (Root & "/quality.toml");
   Assert (Hostkit.FS.Delete_File (Root & "/fifo"), "isolated FIFO cleanup");
   Quality_Manager.Deployment.Inspect (Settings, Expected, Value, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success and then not Quality_Manager.Deployment.Accepted (Value),
           "missing owner identity adapter cannot qualify deployment");
   Expected.Executable_SHA256 (Quality_Manager.Deployment.Runner) := To_Unbounded_String ([1 .. 64 => '0']);
   Refused ("executable substitution refuses");
   Settings.Model_Runner_Executable := To_Unbounded_String (Root & "/missing-runner");
   Refused ("missing executable refuses without being created");
   Assert (not Ada.Directories.Exists (Root & "/missing-runner"), "inspection cannot install a missing executable");
   for Text of Quality_Manager.CLI.Argument_Vectors.Vector'
     (["{}", "{""schema_version"":2}", "{""schema_version"":1,""schema_version"":1}"])
   loop
      Put (Root & "/evidence.json", Text);
      Quality_Manager.Deployment.Evidence.Inspect (Settings, Root & "/evidence.json", Value, Result);
      Assert (Result.Kind /= Quality_Manager.Results.Success
              and then not Quality_Manager.Deployment.Accepted (Value),
              "missing, unsupported or duplicate expectations cannot qualify deployment");
   end loop;
   Ada.Directories.Delete_Tree (Root);
end Test_Deployment_Inspection;
