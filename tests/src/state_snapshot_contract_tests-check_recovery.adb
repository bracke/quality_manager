with Ada_Quality.Operation_Execution;
with Ada_Quality.Operation_Protocol;
with Ada_Quality.Policy;
with Ada_Quality.Storage.Operations;
with Quality_Manager.Config;
with Quality_Manager.Integrations.Quality.Operations;
with Quality_Manager.Journal;

separate (State_Snapshot_Contract_Tests)
procedure Check_Recovery (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package B renames QM_Backup_Inventory;
   package Schedule renames B.Publication.Schedule;
   package Config renames Quality_Manager.Config;
   package Quality renames Quality_Manager.Integrations.Quality;
   package Ops renames Quality.Operations;
   package J renames Quality_Manager.Journal;
   package D renames Ada.Directories;
   package Files renames Project_Tools.Files;
   use type Config.Project_Mode;
   package Engine renames Ada_Quality.Operation_Execution;
   package Protocol renames Ada_Quality.Operation_Protocol;
   package Store renames A.Operations;
   package AO renames Engine.O;
   use type AO.Operation_State;
   use type AO.Request_Digest;
   use type AO.Fencing_Token;
   use type Schedule.Outcome;
   function U (Value : String) return Unbounded_String renames To_Unbounded_String;
   Root : constant String := T.Fresh_Temp_Dir ("observe-recovery");
   Config_File : constant String := Root & "/deployment.json";
   Example : constant String := Files.Read_Raw_File ("config/production-observe.example.json");
   Marker : constant String := "/tmp/qm-production-config-fixture";
   Pos : constant Positive := Ada.Strings.Fixed.Index (Example, Marker);
   LF : constant Character := ASCII.LF;
   Project : constant String := Root & "/native";
   State : constant String := Root & "/state";
   Policy : constant String := Root & "/policies/quality.toml";
   Tool : constant String := D.Full_Name ("../ada_quality/bin/ada-quality");
   Runner : constant String := "/usr/bin/false";
   Restored : constant String := Root & "/restore-staging/verified";
   DB : C.Store;
   Registry : A.Store;
   Paths, Identities : Texts;
   Settings : Config.Settings;
   Status : R.Operation_Result;
   Adapter : Quality.Adapter;
   Eligible : Quality.Project_Vectors.Vector;
   Id : Positive;
   Request, Recovered : Ops.Binding;
   Receipt, Replay : Store.Snapshot;
   Caller : AO.Operation_Id;
   Worker : AO.Worker_Id;
   Bound : AO.Assessment_Request;
   Rules : Ada_Quality.Policy.Load_Result;
   function Same_Run return Boolean is
     (Replay.State = AO.Completed and then Replay.Run_Id = Receipt.Run_Id and then
      Replay.Fence = Receipt.Fence and then Replay.Digest = Receipt.Digest and then not Replay.Created);
   Payload : Unbounded_String;
   Inputs : B.Bindings;
   Operation : constant String := "assessment:1";
   procedure Check (Step : String) is
   begin
      Assert (Status.Kind = R.Success, Step & " " & R.Message (Status));
   end Check;
   procedure Advance (Before, After : J.Journal_State) is
   begin
      C.Advance_Operation (DB, 1, Before, After, Operation, "", Status);
      Check ("journal " & After'Image);
   end Advance;
   procedure Git (Args : Hostkit.String_Vectors.Vector) is
      Reply : constant Hostkit.Process.Process_Outcome := Hostkit.Process.Run_Captured
        ("/usr/bin/git", Args, Working_Directory => Project, Timeout_Ms => 10_000);
   begin
      Assert (Reply.Started and then Reply.Exit_Status = 0, "drill Git setup");
   end Git;
   function Input (Kind : B.External_Role; File : String) return B.Requirement is
     (Kind, U (File), U (GNAT.SHA256.Digest (Files.Read_Raw_File (File))));
   function Tick return Schedule.Report is
     (Schedule.Portfolio (Inputs, [Input (B.Configuration, Config_File), Input (B.Policy, Policy)], Runner,
                          To_String (Settings.Production.Backup_Directory), State, 100,
                          Settings.Production.Backup_Interval_Seconds, Settings.Production.Retained_Recovery_Points,
                          Schedule.Tick));
begin
   Files.Write_Raw_File (Config_File, Example (1 .. Pos - 1) & Root & Example (Pos + Marker'Length .. Example'Last));
   Config.Load_Production (Config_File, "local-observe", Settings, Status);
   Check ("load observation configuration");
   Assert (Settings.Production.Global_Mode = Config.Observe and then
           Settings.Production.Onboarding_Mode = Config.Observe, "observe ceiling");
   for Path of Texts'([U (State), Settings.Production.Backup_Directory, Settings.Production.Restore_Staging,
                      U (Root & "/policies")]) loop
      D.Create_Directory (To_String (Path));
      Assert (Hostkit.Fs.Make_Private (To_String (Path)), "private drill directory");
   end loop;
   Create (Root, Paths, Identities);
   Inputs := [(Settings.Coordinator_Database, Identities (Coordinator)),
              (Settings.Quality_Database, Identities (Assessment)), (Settings.Improve_State, Identities (Improvement))];
   for Who in B.Owner loop
      D.Rename (To_String (Paths (Owner'Value (Who'Image))), To_String (Inputs (Who).Path));
   end loop;
   Files.Write_Raw_File (Policy, "require_clean_worktree = false" & LF & "process_timeout_seconds = 30" & LF);
   D.Create_Path (Project & "/src");
   D.Create_Path (Project & "/alire");
   Files.Write_Raw_File (Project & "/alire.toml", "name = ""native""" & LF & "version = ""0.1.0""" & LF
                         & "description = ""Recovery drill""" & LF & "licenses = ""MIT""" & LF
                         & "project-files = [""native.gpr""]" & LF);
   Files.Write_Raw_File (Project & "/alire/alire.lock", "[solution.context]" & LF & "solved = true" & LF);
   Files.Write_Raw_File (Project & "/native.gpr", "project Native is for Source_Dirs use (""src""); "
                         & "for Object_Dir use ""obj""; end Native;" & LF);
   Files.Write_Raw_File (Project & "/src/probe.ads", "package Probe is Answer : constant := 42; end Probe;" & LF);
   Git ([U ("init"), U ("-q")]);
   Git ([U ("add"), U ("alire.toml"), U ("native.gpr"), U ("src")]);
   Git ([U ("-c"), U ("user.name=Fixture"), U ("-c"), U ("user.email=test@example.invalid"),
         U ("commit"), U ("--no-gpg-sign"), U ("-qm"), U ("drill")]);
   A.Open (Registry, To_String (Settings.Quality_Database), Create_If_Missing => False);
   Id := Ada_Quality.Storage.Registry.Add_Project (Registry, Project);
   A.Close (Registry);
   Quality.Initialize (Adapter, Tool, To_String (Settings.Quality_Database), Root, Policy);
   Quality.Discover_Eligible (Adapter, Root, To_String (Identities (Assessment)), Eligible, Status);
   Check ("discover");
   Assert (Eligible.Last_Index = 1 and then Eligible.First_Element.Quality_Project_Id = Id
           and then Eligible.First_Element.Canonical_Path = Project, "wrong discovery");
   Rules := Ada_Quality.Policy.Load (Policy);
   Assert (Rules.Success and then AO.Parse_Operation_Id (Operation, Caller)
           and then AO.Parse_Worker_Id ("drill-worker", Worker), "policy or caller " & To_String (Rules.Error));
   A.Open (Registry, To_String (Settings.Quality_Database), Create_If_Missing => False);
   Bound := Engine.Bind_Request (Registry, Caller, Id, Rules.Value, "attempt-1");
   Ops.Decode_Request (Protocol.Render_Request (Bound), Request, Status);
   Check ("bind");
   C.Open (DB, To_String (Settings.Coordinator_Database), True, Status, Require_Existing => True);
   Check ("coordinator");
   C.Prepare_Operation (DB, 1, "assessment", Ops.Digest (Request), Operation, Status, Ops.Encoded (Request));
   Check ("prepare");
   Advance (J.Prepared, J.Invoking);
   Receipt := Engine.Execute (Registry, Bound, Worker, Rules.Value);
   A.Close (Registry);
   Assert (Receipt.State = AO.Completed and then Receipt.Run_Id > 0, "assessment " & Receipt.State'Image);
   Advance (J.Invoking, J.Reconciling);
   Advance (J.Reconciling, J.Committed);
   C.Close (DB, Status);
   Check ("close");
   declare
      Point : constant Schedule.Report := Tick;
      Data : B.Inventory;
   begin
      Assert (Point.State = Schedule.Published and then Tick.State = Schedule.Idle, "duplicate publication");
      Data := B.Publication.Restoration.Stage
        (To_String (Settings.Production.Backup_Directory & "/" & Point.Leaf), To_String (Point.SHA256),
         Runner, Restored, Inputs, [(U (Project), Identities (Execution))]);
      Assert (Data.Evidence_Checked and then Data.Native.Last_Index = 1, "unverified recovery");
   end;
   C.Open (DB, Restored & "/databases/coordinator", False, Status, Require_Existing => True);
   Check ("restored coordinator");
   C.Read_Operation_Binding (DB, 1, C.Producer_Request, Payload, Status);
   Check ("restored request");
   C.Close (DB, Status);
   Check ("restored close");
   Ops.Decode_Request (To_String (Payload), Recovered, Status);
   Check ("decode");
   Assert (Ops.Digest (Recovered) = Ops.Digest (Request), "different original request");
   Rules := Ada_Quality.Policy.Load (Restored & "/POLICY/2");
   Assert (Rules.Success, "missing restored policy");
   A.Open (Registry, Restored & "/databases/assessment", Create_If_Missing => False);
   Replay := Store.Lookup (Registry, Caller);
   Assert (Same_Run, "lost original run");
   Replay := Engine.Execute (Registry, Protocol.Parse_Request (Ops.Encoded (Recovered)), Worker, Rules.Value);
   Assert (Same_Run, "replay allocated a new run or fence");
   A.Close (Registry);
   declare
      View : Ada_Quality.Reporting.Session;
   begin
      Ada_Quality.Reporting.Open (View, Restored & "/databases/assessment");
      Assert (Ada_Quality.Reporting.Runs (View).Last_Index = 1, "duplicate restored assessment");
      Ada_Quality.Reporting.Close (View);
   end;
   T.Cleanup (Root);
end Check_Recovery;
