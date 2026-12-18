with Ada.Directories;
with Hostkit;
with Hostkit.Host;
with Hostkit.Process;
with Ada.Command_Line;
with Ada.Calendar;
with Ada.Calendar.Conversions;
with Interfaces;
with Ada.Exceptions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;

with Quality_Manager;
with Quality_Manager.Approvals;
with Quality_Manager.Campaigns;
with Quality_Manager.CLI;
with Quality_Manager.Config;
with Quality_Manager.Deployment;
with Quality_Manager.Deployment.Evidence;
with Quality_Manager.Deployment.Installation;
with Quality_Manager.Identities;
with Quality_Manager.Integrations.JSON_CLI;
with Quality_Manager.Integrations.Quality;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Integrations.Summary;
with Quality_Manager.Maintenance;
with Quality_Manager.Maintenance.Service;
with Quality_Manager.Recovery;
with Quality_Manager.Releases;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Reporting;
with Quality_Manager.Results;
with Quality_Manager.Storage;
with Quality_Manager.Notification_Commands;
with Quality_Manager.Resource_Commands;
with Quality_Manager.Integration_Authority;

procedure Main is
   --  Run the Quality Manager command-line application.
   use type Quality_Manager.CLI.Command_Kind;
   use type Quality_Manager.Results.Result_Kind;

   Arguments : Quality_Manager.CLI.Argument_Vectors.Vector;
   Options   : Quality_Manager.CLI.Options;
   Settings  : Quality_Manager.Config.Settings;
   Result    : Quality_Manager.Results.Operation_Result;

   procedure Report_Failure is
   begin
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error, Quality_Manager.Results.Message (Result));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end Report_Failure;

   procedure Run_Integration_Authority is
      Reply : Unbounded_String;
   begin
      if Options.Command = Quality_Manager.CLI.Authorize_Recovery_Command then
         Quality_Manager.Integration_Authority.Run_Recovery
           (To_String (Options.Database_Path), To_String (Options.Request_Path), Reply, Result);
      else
         Quality_Manager.Integration_Authority.Run
           (To_String (Options.Database_Path), To_String (Options.Request_Path), Reply, Result);
      end if;
      if Result.Kind = Quality_Manager.Results.Success then Ada.Text_IO.Put_Line (To_String (Reply));
      else Report_Failure;
      end if;
   end Run_Integration_Authority;

   procedure Run_Deployment is
      package I renames Quality_Manager.Deployment.Installation;
      Value : I.Plan;
   begin
      if Options.Command = Quality_Manager.CLI.Deployment_Plan_Command then
         I.Prepare (To_String (Options.Config_Path), To_String (Options.Deployment_Evidence),
                    To_String (Options.Deployment_Request), To_String (Options.Deployment_Policy), Value, Result);
         if Result.Kind = Quality_Manager.Results.Success then Ada.Text_IO.Put_Line (I.Encode (Value)); end if;
      else
         I.Load (To_String (Options.Deployment_Plan), To_String (Options.Deployment_Policy), Value, Result);
         if Result.Kind = Quality_Manager.Results.Success then
            I.Apply (Value, To_String (Options.Deployment_Authority),
                     Interfaces.Unsigned_64 (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)), Result);
         end if;
         if Result.Kind = Quality_Manager.Results.Success then
            Ada.Text_IO.Put_Line
              ("{""schema_version"":1,""kind"":""deployment-installation-result"",""plan_sha256"":"""
               & I.Fingerprint (Value) & """,""applied"":true,""activation"":false}");
         end if;
      end if;
      if Result.Kind /= Quality_Manager.Results.Success then Report_Failure; end if;
   end Run_Deployment;

   function View_For
     (Command : Quality_Manager.CLI.Command_Kind) return Quality_Manager.Reporting.Operational_View is
     (case Command is
         when Quality_Manager.CLI.Status_Command    => Quality_Manager.Reporting.Overall_Status,
         when Quality_Manager.CLI.Queue_Command     => Quality_Manager.Reporting.Queue_Status,
         when Quality_Manager.CLI.Approvals_Command => Quality_Manager.Reporting.Approval_Status,
         when Quality_Manager.CLI.History_Command   => Quality_Manager.Reporting.Workflow_History,
         when Quality_Manager.CLI.Events_Command    => Quality_Manager.Reporting.Event_Stream,
         when Quality_Manager.CLI.Recover_Command   => Quality_Manager.Reporting.Recovery_Status,
         when others => raise Program_Error);

   procedure Run_Campaign_Command is
      Store        : aliased Quality_Manager.Storage.Store;
      Context      : Quality_Manager.Campaigns.Context;
      Summary      : Quality_Manager.Integrations.Summary.Adapter;
      Close_Result : Quality_Manager.Results.Operation_Result;
   begin
      Quality_Manager.Config.Load
        (To_String (Options.Config_Path), Options.Config_Explicit, Settings, Result);
      if Result.Kind = Quality_Manager.Results.Success then
         Quality_Manager.Storage.Open
           (Store, To_String (Settings.Coordinator_Database), True, Result);
      end if;
      if Result.Kind = Quality_Manager.Results.Success then
         Quality_Manager.Campaigns.Initialize (Context, Store'Unchecked_Access);
         Quality_Manager.Integrations.Summary.Initialize
           (Summary, To_String (Settings.Ada_Quality_Summary_Executable),
            To_String (Settings.Quality_Database));
         case Options.Command is
            when Quality_Manager.CLI.Campaign_Create_Command =>
               Quality_Manager.Campaigns.Create
                 (Context, To_String (Options.Primary_Value), Result);
            when Quality_Manager.CLI.Campaign_Start_Command =>
               Quality_Manager.Campaigns.Start
                 (Context, To_String (Options.Primary_Value), Result);
            when Quality_Manager.CLI.Campaign_Pause_Command =>
               Quality_Manager.Campaigns.Pause
                 (Context, To_String (Options.Primary_Value), Result);
            when Quality_Manager.CLI.Campaign_Resume_Command =>
               Quality_Manager.Campaigns.Resume
                 (Context, To_String (Options.Primary_Value), Result);
            when Quality_Manager.CLI.Campaign_Reconcile_Command =>
               Quality_Manager.Campaigns.Reconcile
                 (Context, Summary, To_String (Options.Primary_Value), Result);
            when others =>
               Result := Quality_Manager.Results.Make_Result
                 (Quality_Manager.Results.Invalid_Request,
                  "invalid campaign command", "qm.cli.campaign-command");
         end case;
      end if;
      if Quality_Manager.Storage.Is_Open (Store) then
         Quality_Manager.Storage.Close (Store, Close_Result);
         if Result.Kind = Quality_Manager.Results.Success
           and then Close_Result.Kind /= Quality_Manager.Results.Success
         then
            Result := Close_Result;
         end if;
      end if;
   end Run_Campaign_Command;
   procedure Run_Doctor is
      Runner   : Quality_Manager.Integrations.Runner.Adapter;
      Response : Quality_Manager.Integrations.JSON_CLI.Response;
      Inspection : Quality_Manager.Deployment.Observation;
   begin
      Quality_Manager.Config.Load
        (To_String (Options.Config_Path), Options.Config_Explicit, Settings, Result);
      if Result.Kind /= Quality_Manager.Results.Success then
         Report_Failure;
         return;
      end if;
      if Settings.Production.Validated then
         Quality_Manager.Deployment.Evidence.Inspect
           (Settings, To_String (Options.Deployment_Evidence), Inspection, Result);
         if Result.Kind /= Quality_Manager.Results.Success then Report_Failure; return; end if;
         Ada.Text_IO.Put_Line (Quality_Manager.Reporting.Doctor
           (Settings, Options.Format, Result, Quality_Manager.Deployment.Fingerprint (Inspection)));
         return;
      elsif Length (Options.Deployment_Evidence) > 0 then
         Result := Quality_Manager.Results.Make_Result
           (Quality_Manager.Results.Invalid_Request, "deployment evidence requires production configuration");
         Report_Failure;
         return;
      end if;
      Quality_Manager.Integrations.Runner.Initialize
        (Runner, To_String (Settings.Model_Runner_Executable));
      Quality_Manager.Integrations.Runner.Capabilities (Runner, Response);
      Ada.Text_IO.Put_Line
        (Quality_Manager.Reporting.Doctor (Settings, Options.Format, Response.Status));
      if Response.Status.Kind /= Quality_Manager.Results.Success then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
   end Run_Doctor;

   procedure Run_Maintenance is
   begin
      if Length (Options.Supervision) > 0 then
         Quality_Manager.Maintenance.Service.Tick
           (To_String (Options.Config_Path), To_String (Options.Deployment_Evidence),
            To_String (Options.Deployment_Policy), To_String (Options.Supervision), Result);
         if Result.Kind /= Quality_Manager.Results.Success then Report_Failure;
         else Ada.Text_IO.Put_Line (Quality_Manager.Results.Message (Result)); end if;
         return;
      end if;
      Quality_Manager.Maintenance.Run_Configured_Cycle
        (To_String (Options.Project_Selector), Options.Dry_Run,
         To_String (Options.Config_Path), Options.Config_Explicit);
   exception
      when Error : Quality_Manager.Maintenance.Maintenance_Error =>
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Message (Error));
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end Run_Maintenance;

   procedure Run_Daemon is
   begin
      loop
         begin
            Quality_Manager.Maintenance.Run_Configured_Cycle
              (To_String (Options.Project_Selector), Options.Dry_Run,
               To_String (Options.Config_Path), Options.Config_Explicit);
         exception
            when Error : Quality_Manager.Maintenance.Maintenance_Error =>
               Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Message (Error));
               Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
               exit;
         end;
         exit when Options.Once;
         delay 60.0;
      end loop;
   end Run_Daemon;

   procedure Run_Operational_View is
      Store        : Quality_Manager.Storage.Store;
      Close_Result : Quality_Manager.Results.Operation_Result;
      Output       : Unbounded_String;
   begin
      Quality_Manager.Config.Load
        (To_String (Options.Config_Path), Options.Config_Explicit, Settings, Result);
      if Result.Kind = Quality_Manager.Results.Success then
         Quality_Manager.Storage.Open
           (Store, To_String (Settings.Coordinator_Database), False, Result);
      end if;
      if Result.Kind = Quality_Manager.Results.Success then
         Output := To_Unbounded_String
           (Quality_Manager.Reporting.Operational
              (Store, View_For (Options.Command), Options.Format, Result));
      end if;
      if Quality_Manager.Storage.Is_Open (Store) then
         Quality_Manager.Storage.Close (Store, Close_Result);
         if Result.Kind = Quality_Manager.Results.Success
           and then Close_Result.Kind /= Quality_Manager.Results.Success
         then
            Result := Close_Result;
         end if;
      end if;
      if Result.Kind = Quality_Manager.Results.Success then
         Ada.Text_IO.Put_Line (To_String (Output));
      else
         Report_Failure;
      end if;
   end Run_Operational_View;

   procedure Run_Reconcile_Assessment is
      Store        : Quality_Manager.Storage.Store;
      Quality      : Quality_Manager.Integrations.Quality.Adapter;
      Close_Result : Quality_Manager.Results.Operation_Result;
   begin
      Quality_Manager.Config.Load
        (To_String (Options.Config_Path), Options.Config_Explicit, Settings, Result);
      if Result.Kind = Quality_Manager.Results.Success then
         Quality_Manager.Storage.Open
           (Store, To_String (Settings.Coordinator_Database), True, Result);
      end if;
      if Result.Kind = Quality_Manager.Results.Success then
         Quality_Manager.Integrations.Quality.Initialize
           (Quality, To_String (Settings.Ada_Quality_Executable),
            To_String (Settings.Quality_Database),
            Policy_Path => To_String (Settings.Quality_Policy));
         begin
            Quality_Manager.Recovery.Reconcile_Assessment
              (Store, Quality,
               Quality_Manager.Identities.Operation_Id'Value (To_String (Options.Primary_Value)),
               Positive'Value (To_String (Options.Secondary_Value)), Result);
         exception
            when Constraint_Error =>
               Result := Quality_Manager.Results.Make_Result
                 (Quality_Manager.Results.Invalid_Request,
                  "operation and run must be positive integers",
                  "qm.cli.reconcile-assessment");
         end;
      end if;
      if Quality_Manager.Storage.Is_Open (Store) then
         Quality_Manager.Storage.Close (Store, Close_Result);
         if Result.Kind = Quality_Manager.Results.Success
           and then Close_Result.Kind /= Quality_Manager.Results.Success
         then
            Result := Close_Result;
         end if;
      end if;
      if Result.Kind /= Quality_Manager.Results.Success then
         Report_Failure;
      end if;
   end Run_Reconcile_Assessment;

   procedure Run_Release_Command is
   begin
      case Options.Command is
         when Quality_Manager.CLI.Release_Create_Command =>
            Quality_Manager.Releases.Create_Configured
              (To_String (Options.Primary_Value), To_String (Options.Secondary_Value),
               To_String (Options.Config_Path), Options.Config_Explicit);
         when Quality_Manager.CLI.Release_Qualify_Command =>
            Quality_Manager.Releases.Qualify_Configured
              (To_String (Options.Primary_Value),
               To_String (Options.Config_Path), Options.Config_Explicit, Dry_Run => Options.Dry_Run);
         when Quality_Manager.CLI.Release_Export_Command =>
            Quality_Manager.Releases.Export_Evidence_Configured
              (To_String (Options.Primary_Value), To_String (Options.Secondary_Value),
               To_String (Options.Config_Path), Options.Config_Explicit);
         when Quality_Manager.CLI.Release_Retry_Command =>
            Quality_Manager.Releases.Qualify_Configured
              (To_String (Options.Primary_Value), To_String (Options.Config_Path), Options.Config_Explicit,
               Retry_Authorization => To_String (Options.Secondary_Value));
         when others =>
            null;
      end case;
   exception
      when Error : Quality_Manager.Releases.Release_Error =>
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Message (Error));
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end Run_Release_Command;


   procedure Run_Release_Artifact_Command is
   begin
      case Options.Command is
         when Quality_Manager.CLI.Release_Keygen_Command =>
            Quality_Manager.Release_Artifacts.Generate_Keypair
              (To_String (Options.Primary_Value), To_String (Options.Secondary_Value), Result);
         when Quality_Manager.CLI.Release_Sign_Command =>
            Quality_Manager.Release_Artifacts.Sign
              (To_String (Options.Primary_Value), To_String (Options.Secondary_Value), Result);
         when Quality_Manager.CLI.Release_Verify_Command =>
            Quality_Manager.Release_Artifacts.Verify
              (To_String (Options.Primary_Value), To_String (Options.Secondary_Value), Result);
         when Quality_Manager.CLI.Release_SBOM_Command =>
            Quality_Manager.Release_Artifacts.Generate_SBOM
              (To_String (Options.Primary_Value), To_String (Options.Secondary_Value), Result);
         when others =>
            Result := Quality_Manager.Results.Make_Result
              (Quality_Manager.Results.Invalid_Request,
               "invalid release artifact command", "qm.cli.release-artifact");
      end case;
      if Result.Kind /= Quality_Manager.Results.Success then
         Report_Failure;
      end if;
   end Run_Release_Artifact_Command;

   procedure Run_Approval_Command is
      Store        : Quality_Manager.Storage.Store;
      Close_Result : Quality_Manager.Results.Operation_Result;
   begin
      Quality_Manager.Config.Load
        (To_String (Options.Config_Path), Options.Config_Explicit, Settings, Result);
      if Result.Kind = Quality_Manager.Results.Success then
         Quality_Manager.Storage.Open
           (Store, To_String (Settings.Coordinator_Database), True, Result);
      end if;
      if Result.Kind = Quality_Manager.Results.Success then
         Quality_Manager.Approvals.Apply_Decision
           (Store, To_String (Options.Primary_Value),
            Options.Command = Quality_Manager.CLI.Approve_Command, Result);
      end if;
      if Quality_Manager.Storage.Is_Open (Store) then
         Quality_Manager.Storage.Close (Store, Close_Result);
         if Result.Kind = Quality_Manager.Results.Success
           and then Close_Result.Kind /= Quality_Manager.Results.Success
         then
            Result := Close_Result;
         end if;
      end if;
      if Result.Kind /= Quality_Manager.Results.Success then
         Report_Failure;
      end if;
   end Run_Approval_Command;
   procedure Dependencies is
      Program : constant String :=
        Ada.Directories.Containing_Directory (Hostkit.Host.Executable_Path) & "/qm_dependencies";
      Args : Hostkit.String_Vectors.Vector;
      Status : Integer;
   begin
      for J in 2 .. Ada.Command_Line.Argument_Count loop
         Args.Append (To_Unbounded_String (Ada.Command_Line.Argument (J)));
      end loop;
      if not Hostkit.Process.Is_Runnable (Program) then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "cannot start the adjacent qm_dependencies executable");
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      elsif not Hostkit.Process.Run (Program, Args, Status) or else Status /= 0 then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
   end Dependencies;
begin
   if Ada.Command_Line.Argument_Count > 0 and then Ada.Command_Line.Argument (1) = "dependencies" then
      Dependencies;
      return;
   end if;
   for Index in 1 .. Ada.Command_Line.Argument_Count loop
      Arguments.Append (Ada.Command_Line.Argument (Index));
   end loop;

   if not Arguments.Is_Empty and then Arguments.First_Element in "notifications" | "resources" then
      declare
         Reply : Unbounded_String;
      begin
         if Arguments.First_Element = "resources" then
            Quality_Manager.Resource_Commands.Run (Arguments, Reply, Result);
         else
            Quality_Manager.Notification_Commands.Run (Arguments, Reply, Result);
         end if;
         if Result.Kind = Quality_Manager.Results.Success then Ada.Text_IO.Put_Line (To_String (Reply));
         else Report_Failure;
         end if;
      end;
      return;
   end if;
   Quality_Manager.CLI.Parse (Arguments, Options, Result);
   if Result.Kind /= Quality_Manager.Results.Success then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Quality_Manager.Results.Message (Result));
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Quality_Manager.CLI.Usage);
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   case Options.Command is
      when Quality_Manager.CLI.Help_Command =>
         Ada.Text_IO.Put_Line (Quality_Manager.CLI.Usage);
      when Quality_Manager.CLI.Version_Command =>
         Ada.Text_IO.Put_Line (Quality_Manager.Application_Name & " " & Quality_Manager.Version);
      when Quality_Manager.CLI.Authorize_Integration_Command | Quality_Manager.CLI.Authorize_Recovery_Command =>
         Run_Integration_Authority;
      when Quality_Manager.CLI.Doctor_Command =>
         Run_Doctor;
      when Quality_Manager.CLI.Deployment_Plan_Command | Quality_Manager.CLI.Deployment_Apply_Command =>
         Run_Deployment;
      when Quality_Manager.CLI.Maintenance_Command =>
         Run_Maintenance;
      when Quality_Manager.CLI.Daemon_Command =>
         Run_Daemon;
      when Quality_Manager.CLI.Status_Command
         | Quality_Manager.CLI.Queue_Command
         | Quality_Manager.CLI.Approvals_Command
         | Quality_Manager.CLI.History_Command
         | Quality_Manager.CLI.Events_Command
         | Quality_Manager.CLI.Recover_Command =>
         Run_Operational_View;
      when Quality_Manager.CLI.Reconcile_Assessment_Command =>
         Run_Reconcile_Assessment;
      when Quality_Manager.CLI.Campaign_Create_Command
         | Quality_Manager.CLI.Campaign_Start_Command
         | Quality_Manager.CLI.Campaign_Pause_Command
         | Quality_Manager.CLI.Campaign_Resume_Command
         | Quality_Manager.CLI.Campaign_Reconcile_Command =>
         Run_Campaign_Command;
         if Result.Kind /= Quality_Manager.Results.Success then
            Report_Failure;
         end if;
      when Quality_Manager.CLI.Release_Create_Command
         | Quality_Manager.CLI.Release_Qualify_Command
         | Quality_Manager.CLI.Release_Retry_Command
         | Quality_Manager.CLI.Release_Export_Command =>
         Run_Release_Command;
      when Quality_Manager.CLI.Release_Keygen_Command
         | Quality_Manager.CLI.Release_Sign_Command
         | Quality_Manager.CLI.Release_Verify_Command
         | Quality_Manager.CLI.Release_SBOM_Command =>
         Run_Release_Artifact_Command;
      when Quality_Manager.CLI.Approve_Command | Quality_Manager.CLI.Reject_Command =>
         Run_Approval_Command;
   end case;
end Main;
