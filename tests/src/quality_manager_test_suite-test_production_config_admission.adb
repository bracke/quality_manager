separate (Quality_Manager_Test_Suite)
procedure Test_Production_Config_Admission (Item : in out Fixture) is
   pragma Unreferenced (Item);
   Settings : Quality_Manager.Config.Settings;
   Result : Quality_Manager.Results.Operation_Result;
   Before : constant String := Ada.Directories.Current_Directory;
begin
   Quality_Manager.Config.Load ("fixtures/phase12-production-config.json", True, Settings, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success,
           "complete versioned production configuration must be accepted: " & Quality_Manager.Results.Message (Result));
   Assert (Settings.Assessment_Workers = 2 and then Settings.Agent_Workers = 1 and then Settings.Dry_Run,
           "production admission retains bounded maintenance and conservative execution defaults");
   Assert (To_String (Settings.Coordinator_Database) = "/tmp/qm-production-config-fixture/state/coordinator.db",
           "production runtime paths resolve against the explicit installation root");
   Assert (Ada.Directories.Current_Directory = Before,
           "configuration loading cannot change the process directory");
   Assert (not Ada.Directories.Exists ("/tmp/qm-production-config-fixture"),
           "configuration loading cannot deploy files or initialize databases");
end Test_Production_Config_Admission;
