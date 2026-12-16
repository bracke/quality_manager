separate (Quality_Manager_Test_Suite)
procedure Test_Production_Config_Guards (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package D renames Jsonlib.Documents;
   use type D.Value_Kind;
   use type Quality_Manager.Config.Settings;
   use type Quality_Manager.Config.Project_Mode;
   use type Quality_Manager.Config.Notification_Transport;
   type String_List is array (Positive range <>) of Unbounded_String;
   Doc : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Settings : Quality_Manager.Config.Settings;
   Result : Quality_Manager.Results.Operation_Result;
   Path : constant String := "/tmp/qm-phase12-production-config-guards.json";
   Initial_Directory : constant String := Ada.Directories.Current_Directory;

   function Fixture_Text return String is
      File : Ada.Text_IO.File_Type;
      Text : Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, "fixtures/phase12-production-config.json");
      while not Ada.Text_IO.End_Of_File (File) loop
         Append (Text, Ada.Text_IO.Get_Line (File) & ASCII.LF);
      end loop;
      Ada.Text_IO.Close (File);
      return To_String (Text);
   end Fixture_Text;
   Template : constant String := Fixture_Text;

   procedure Write (Text : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Text);
      Ada.Text_IO.Close (File);
   end Write;

   procedure Fresh is
   begin
      Jsonlib.Parsers.Parse (Template, Doc, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "permanent production fixture is valid JSON");
   end Fresh;

   function Group_Node (Group : String) return D.Node is
     (if Group = "" then Doc.Root else Doc.Member (Doc.Root, Group));

   procedure Check (Expected : Quality_Manager.Results.Result_Kind := Quality_Manager.Results.Invalid_Request) is
   begin
      Write (Jsonlib.Serializers.To_String (Doc));
      Settings := Quality_Manager.Config.Defaults;
      Settings.Assessment_Workers := 7;
      Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
      Assert (Result.Kind = Expected, "production refusal: " & Quality_Manager.Results.Message (Result));
      Assert (Settings = Quality_Manager.Config.Defaults, "refusal publishes no partial settings");
      Assert (Quality_Manager.Results.Message (Result)'Length > 0, "refusal has a diagnostic");
   end Check;

   procedure Change_String (Group, Key, Value : String) is
   begin
      Fresh;
      Doc.Set_Member (Group_Node (Group), Key, Doc.New_String (Value));
      Check;
   end Change_String;

   procedure Check_Leaf_Fields (Group : String) is
      Original : D.Document;
      Original_Error : Jsonlib.Errors.Error_Info;
      Parent : D.Node;
   begin
      Jsonlib.Parsers.Parse (Template, Original, Original_Error);
      Assert (not Jsonlib.Errors.Failed (Original_Error), "original fixture parses");
      Parent := (if Group = "" then Original.Root else Original.Member (Original.Root, Group));
      for Index in 1 .. Original.Length (Parent) loop
         declare
            Key : constant String := Original.Name (Parent, Index);
            Node : constant D.Node := Original.Member (Parent, Key);
         begin
            if Original.Kind (Node) /= D.Object_Value then
               Fresh;
               if not (Group = "onboarding" and then Key = "default_mode") then
                  Assert (Doc.Remove_Member (Group_Node (Group), Key), "remove required field");
                  Check;
               end if;
               Fresh;
               Doc.Set_Member (Group_Node (Group), Key, Doc.New_Null);
               Check;
               Fresh;
               Doc.Insert (Group_Node (Group), Key, Doc.New_Null);
               Check;
               Fresh;
               if Original.Kind (Node) = D.String_Value then
                  Doc.Set_Member (Group_Node (Group), Key, Doc.New_Integer (1));
               else
                  Doc.Set_Member (Group_Node (Group), Key, Doc.New_String ("true"));
               end if;
               Check;
            end if;
         end;
      end loop;
      Fresh;
      Doc.Insert (Group_Node (Group), "unknown", Doc.New_Boolean (True));
      Check;
   end Check_Leaf_Fields;

   function Loaded_Number (Group, Key : String) return Positive is
      P : Quality_Manager.Config.Production_Options renames Settings.Production;
   begin
      if Group = "maintenance" then
         if Key = "assessment_workers" then return Settings.Assessment_Workers;
         elsif Key = "agent_workers" then return Settings.Agent_Workers;
         elsif Key = "maximum_task_seconds" then return Settings.Maximum_Task_Seconds;
         else return Settings.Remediation_Attempts;
         end if;
      elsif Group = "backup" then
         return (if Key = "interval_seconds" then P.Backup_Interval_Seconds else P.Retained_Recovery_Points);
      elsif Group = "health" then
         return (if Key = "sampling_seconds" then P.Health_Sampling_Seconds else P.Unresponsive_Seconds);
      else
         if Key = "minimum_memory_mib" then return P.Minimum_Memory_MiB;
         elsif Key = "minimum_disk_mib" then return P.Minimum_Disk_MiB;
         elsif Key = "maximum_cpu_percent" then return P.Maximum_CPU_Percent;
         elsif Key = "sampling_seconds" then return P.Resource_Sampling_Seconds;
         elsif Key = "assessment_memory_mib" then return P.Assessment_Memory_MiB;
         elsif Key = "proof_memory_mib" then return P.Proof_Memory_MiB;
         else return P.Agent_Memory_MiB;
         end if;
      end if;
   end Loaded_Number;

   procedure Check_Number (Group, Key : String; Maximum : Positive) is
      type Bound_List is array (Positive range <>) of Long_Long_Integer;
      Bounds : constant Bound_List := [0, -1, Long_Long_Integer (Maximum) + 1, Long_Long_Integer'Last];
   begin
      for Bound of Bounds loop
         Fresh;
         Doc.Set_Member (Group_Node (Group), Key, Doc.New_Integer (Bound));
         Check;
      end loop;
      Fresh;
      Doc.Set_Member (Group_Node (Group), Key, Doc.New_String ("1"));
      Check;
      Fresh;
      Doc.Set_Member (Group_Node (Group), Key, Doc.New_Float (1.0));
      Check;
      for Bound of Bound_List'[1, Long_Long_Integer (Maximum)] loop
         Fresh;
         Doc.Set_Member (Group_Node (Group), Key, Doc.New_Integer (Bound));
         if Group = "health" and then Key = "sampling_seconds" then
            Doc.Set_Member (Group_Node (Group), "unresponsive_seconds", Doc.New_Integer (86_400));
            Write (Jsonlib.Serializers.To_String (Doc));
            Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
            Assert (Result.Kind = Quality_Manager.Results.Success, "inclusive health sampling bound");
            Assert (Loaded_Number (Group, Key) = Positive (Bound), "health bound is retained");
         elsif Group = "health" and then Key = "unresponsive_seconds" and then Bound = 1 then
            --  A one-second health timeout cannot exceed a positive sampling interval.
            Check;
         else
            Write (Jsonlib.Serializers.To_String (Doc));
            Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
            Assert (Result.Kind = Quality_Manager.Results.Success, "inclusive production numeric bound: " & Key);
            Assert (Loaded_Number (Group, Key) = Positive (Bound), "numeric boundary value is retained: " & Key);
         end if;
      end loop;
   end Check_Number;

   procedure Check_Identity is
   begin
      Write (Template);
      Quality_Manager.Config.Load_Production (Path, "other-installation", Settings, Result);
      Assert (Result.Kind = Quality_Manager.Results.Invalid_Request
              and then Settings = Quality_Manager.Config.Defaults, "wrong deployment identity refuses atomically");
      Quality_Manager.Config.Load_Production (Path, "", Settings, Result);
      Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "missing expected identity refuses");
      Quality_Manager.Config.Load_Production ("fixtures/phase12-production-config.json", "local-observe",
                                            Settings, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Settings.Production.Validated,
              "valid reload recovers after refusal");
      Assert (Settings.Production.Global_Mode = Quality_Manager.Config.Observe
              and then Settings.Production.Onboarding_Mode = Quality_Manager.Config.Observe
              and then Settings.Production.Transport = Quality_Manager.Config.Local
              and then Settings.Production.Backup_Interval_Seconds = 3_600
              and then Settings.Production.Retained_Recovery_Points = 2
              and then Settings.Production.Resource_Admission_Enabled
              and then Settings.Production.Minimum_Memory_MiB = 4_096
              and then Settings.Production.Minimum_Disk_MiB = 10_240
              and then Settings.Production.Maximum_CPU_Percent = 85
              and then Settings.Production.Agent_Memory_MiB = 16_384
              and then Settings.Production.Resource_Sampling_Seconds = 10
              and then Settings.Production.Health_Sampling_Seconds = 10
              and then Settings.Production.Unresponsive_Seconds = 60,
              "production typed values survive parsing");
      Assert (To_String (Settings.Quality_Database) = "/tmp/qm-production-config-fixture/state/quality.db"
              and then To_String (Settings.Quality_Policy) = "/tmp/qm-production-config-fixture/policies/quality.toml"
              and then To_String (Settings.Ada_Quality_Executable) = "/tmp/qm-production-config-fixture/bin/ada-quality"
              and then To_String (Settings.Ada_Quality_Summary_Executable)
                = "/tmp/qm-production-config-fixture/bin/ada-quality-summary"
              and then To_String (Settings.Improve_Executable) = "/tmp/qm-production-config-fixture/bin/improve"
              and then To_String (Settings.Improve_Config) = "/tmp/qm-production-config-fixture/policies/improve.toml"
              and then To_String (Settings.Improve_State) = "/tmp/qm-production-config-fixture/state/improve.db"
              and then To_String (Settings.Model_Runner_Evidence_Executable)
                = "/tmp/qm-production-config-fixture/bin/model_runner_evidence",
              "every runtime path survives normalization and parsing");
      Assert (To_String (Settings.Production.State_Directory) = "/tmp/qm-production-config-fixture/state"
              and then To_String (Settings.Production.Backup_Directory) = "/tmp/qm-production-config-fixture/backups"
              and then To_String (Settings.Production.Restore_Staging)
                = "/tmp/qm-production-config-fixture/restore-staging"
              and then To_String (Settings.Production.Root) = "/tmp/qm-production-config-fixture",
              "state, backup and staging paths remain separately bound");
   end Check_Identity;
   procedure Check_Modes is
      type Mode_List is array (Quality_Manager.Config.Project_Mode) of Unbounded_String;
      Names : constant Mode_List :=
        [To_Unbounded_String ("disabled"), To_Unbounded_String ("observe"),
         To_Unbounded_String ("supervised"), To_Unbounded_String ("autonomous")];
   begin
      for Mode in Quality_Manager.Config.Project_Mode loop
         Fresh;
         Doc.Set_Member (Group_Node ("onboarding"), "global_mode", Doc.New_String (To_String (Names (Mode))));
         Doc.Set_Member (Group_Node ("onboarding"), "default_mode", Doc.New_String (To_String (Names (Mode))));
         Write (Jsonlib.Serializers.To_String (Doc));
         Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success
                 and then Settings.Production.Global_Mode = Mode and then Settings.Production.Onboarding_Mode = Mode
                 and then Settings.Dry_Run, "mode parsing cannot grant execution authority");
      end loop;
      Fresh;
      Assert (Doc.Remove_Member (Group_Node ("onboarding"), "default_mode"), "omit optional onboarding mode");
      Write (Jsonlib.Serializers.To_String (Doc));
      Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success
              and then Settings.Production.Onboarding_Mode = Quality_Manager.Config.Observe,
              "Observe is the onboarding default");
      Fresh;
      Doc.Set_Member (Group_Node ("notifications"), "transport", Doc.New_String ("external"));
      Doc.Set_Member (Group_Node ("notifications"), "authority_reference", Doc.New_String ("transport-grant-1"));
      Doc.Set_Member (Group_Node ("resources"), "prefer_interactive", Doc.New_Boolean (False));
      Doc.Set_Member (Group_Node ("runtime"), "model_runner", Doc.New_String ("/opt/qm/bin/../model_runner"));
      Write (Jsonlib.Serializers.To_String (Doc));
      Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success
              and then Settings.Production.Transport = Quality_Manager.Config.External
              and then To_String (Settings.Production.Transport_Authority_Reference) = "transport-grant-1"
              and then To_String (Settings.Model_Runner_Executable) = "/opt/qm/model_runner"
              and then not Settings.Production.Prefer_Interactive and then Settings.Dry_Run,
              "external reference and absolute paths are values, not operational authority");
   end Check_Modes;
begin
   Check_Identity;
   Check_Modes;
   Check_Leaf_Fields ("");
   for Group of String_List'[To_Unbounded_String ("deployment"), To_Unbounded_String ("onboarding"),
                            To_Unbounded_String ("runtime"), To_Unbounded_String ("maintenance"),
                            To_Unbounded_String ("backup"), To_Unbounded_String ("notifications"),
                            To_Unbounded_String ("resources"), To_Unbounded_String ("health")] loop
      Check_Leaf_Fields (To_String (Group));
      Fresh;
      Assert (Doc.Remove_Member (Doc.Root, To_String (Group)), "remove required group");
      Check;
   end loop;
   Fresh;
   Doc.Set_Member (Doc.Root, "schema_version", Doc.New_Integer (2));
   Check (Quality_Manager.Results.Incompatible_Contract);
   Fresh;
   Doc.Set_Member (Doc.Root, "kind", Doc.New_String ("another-contract"));
   Check (Quality_Manager.Results.Incompatible_Contract);
   Change_String ("deployment", "identity", "");
   Change_String ("deployment", "identity", "other/installation");
   Change_String ("deployment", "root", "relative/root");
   Change_String ("deployment", "root", "/");
   Change_String ("deployment", "state", ".");
   Change_String ("deployment", "state", "");
   Change_String ("deployment", "state", "state" & ASCII.LF & "other");
   Change_String ("deployment", "identity", [1 .. 129 => 'a']);
   Change_String ("deployment", "state", [1 .. 4_097 => 'a']);
   Change_String ("onboarding", "default_mode", "autonomous");
   Change_String ("onboarding", "global_mode", "unknown");
   Change_String ("onboarding", "default_mode", "Observe");
   Change_String ("notifications", "transport", "external");
   Change_String ("notifications", "transport", "unknown");
   Change_String ("resources", "unknown_capacity", "allow");
   Change_String ("backup", "directory", "state");
   Change_String ("backup", "directory", "restore-staging");
   Change_String ("backup", "staging", "state");
   Change_String ("backup", "staging", ".");
   Change_String ("runtime", "coordinator_database", "state/quality.db");
   Change_String ("runtime", "improve_state", "state/quality.db");
   Change_String ("runtime", "improve_state", "state/coordinator.db");
   Fresh;
   Doc.Set_Member (Group_Node ("resources"), "enabled", Doc.New_Boolean (False));
   Check;
   Check_Number ("maintenance", "assessment_workers", 64);
   Check_Number ("maintenance", "agent_workers", 64);
   Check_Number ("maintenance", "maximum_task_seconds", 86_400);
   Check_Number ("maintenance", "remediation_attempts", 10);
   Check_Number ("backup", "interval_seconds", 604_800);
   Check_Number ("backup", "retained_points", 10_000);
   Check_Number ("resources", "minimum_memory_mib", 1_048_576);
   Check_Number ("resources", "minimum_disk_mib", 1_000_000_000);
   Check_Number ("resources", "maximum_cpu_percent", 100);
   Check_Number ("resources", "sampling_seconds", 3_600);
   Check_Number ("resources", "assessment_memory_mib", 1_048_576);
   Check_Number ("resources", "proof_memory_mib", 1_048_576);
   Check_Number ("resources", "agent_memory_mib", 1_048_576);
   Check_Number ("health", "sampling_seconds", 3_600);
   Check_Number ("health", "unresponsive_seconds", 86_400);
   Write ("");
   Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
   Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "empty production JSON refuses");
   Write ("{}");
   Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
   Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "incomplete contract refuses");
   Write (Template & " trailing");
   Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
   Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "trailing garbage refuses");
   Write (Template & [1 .. 65_536 => ' ']);
   Quality_Manager.Config.Load_Production (Path, "local-observe", Settings, Result);
   Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "oversized production JSON refuses");
   Write_Text ("");
   Quality_Manager.Config.Load_Production (Base_Path, "local-observe", Settings, Result);
   Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract, "legacy defaults cannot certify production");
   Remove_Test_File;
   Ada.Directories.Delete_File (Path);
   Assert (Ada.Directories.Current_Directory = Initial_Directory, "all validations preserve caller directory");
   Assert (not Ada.Directories.Exists ("/tmp/qm-production-config-fixture"),
           "all validations have no deployment effects");
end Test_Production_Config_Guards;
