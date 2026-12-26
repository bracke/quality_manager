with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.IO_Exceptions;
with Database.UUIDs;
with GNAT.SHA256;
with Quality_Manager.Config;
with Quality_Manager.Deployment.Evidence;
with Quality_Manager.Dispatch;
with Quality_Manager.Model;
with Quality_Manager.Production;
with Quality_Manager.Project_Onboarding;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Release_Policy;
with Quality_Manager.Resources.Estimates;
with Quality_Manager.Source_Bindings;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

package body Quality_Manager.Maintenance.Supervised is
   use Ada.Strings.Unbounded;
   use Results;
   use type Interfaces.Unsigned_64;
   use type Config.Project_Mode;
   use type Model.Work_State;
   use type Integrations.Runner.Execution_State;
   use type Policies.Permission;
   use type Resources.Estimates.Work_Class;
   package S renames Storage;
   package O renames Project_Onboarding;
   subtype Seconds is Interfaces.Unsigned_64;

   function Clock return Seconds is
     (Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));

   function Document (Value : Request) return String is
      use Identities;
      function Field (Data : Text) return Identity_Field is (Text_Value (To_String (Data)));
   begin
      if Value.Attempt_Base > 0 and then Value.Operation /= Execute_Approved then return ""; end if;
      if Value.Issued = 0 or else Value.Expires <= Value.Issued or else Value.Expires - Value.Issued > 3_600
        or else Value.Revision = 0 or else Length (Value.Deployment_Id) = 0
        or else Length (Value.Coordinator) = 0 or else Length (Value.Native_Id) = 0
        or else Length (Value.Project.Quality_Database_Id) = 0 or else Length (Value.Project.Canonical_Path) < 2
        or else Element (Value.Project.Canonical_Path, 1) /= '/'
        or else not Production.Hex (To_String (Value.Config_SHA256))
        or else not Production.Hex (To_String (Value.Inspection))
        or else not Production.Hex (To_String (Value.Policy_SHA256))
        or else Length (Value.Source) = 0 or else Length (Value.Policy) = 0 or else Length (Value.Toolchain) = 0
        or else (Value.Operation = Reconcile_Failure) /= (Value.Failed_Run > 0)
        or else (if Value.Operation = Assess_And_Plan then
                    Length (Value.Model_Id) /= 0 or Length (Value.Work_Id) /= 0 or Value.Work_Generation /= 0
                 elsif Value.Operation in Resume_Planning | Reconcile_Failure then
                    Length (Value.Model_Id) /= 0 or not Production.Hex (To_String (Value.Work_Id))
                    or Value.Work_Generation = 0
                 else not Production.Hex (To_String (Value.Model_Id)) or Length (Value.Work_Id) = 0
                   or Value.Work_Generation = 0)
      then return ""; end if;
      return "qm-supervised-v1 " & Value.Operation'Image & " " & Canonical_Digest
        ([Text_Value ("qm-supervised-v1"),
          Text_Value (Value.Operation'Image & (if Value.Failed_Run > 0 then Value.Failed_Run'Image else "")
                      & (if Value.Attempt_Base > 0 then " batch" & Value.Attempt_Base'Image else "")),
          Field (Value.Coordinator),
          Field (Value.Deployment_Id), Field (Value.Config_SHA256), Field (Value.Inspection),
          Field (Value.Project.Quality_Database_Id), Number_Value (Seconds (Value.Project.Quality_Project_Id)),
          Field (Value.Project.Canonical_Path), Field (Value.Native_Id), Number_Value (Value.Revision),
          Field (Value.Policy_SHA256), Field (Value.Source), Field (Value.Policy), Field (Value.Toolchain),
          Field (Value.Work_Id), Field (Value.Model_Id), Number_Value (Value.Work_Generation),
          Number_Value (Value.Issued), Number_Value (Value.Expires)]) & ASCII.LF;
   end Document;

   procedure Run
     (Value : Request; Config_Path, Evidence_Path, Grant_Path, Public_Path, Trusted_Key_SHA256 : String;
      Global : Policies.Policy_Set; Checks : Health.Snapshot; Demand : Storage.Capacity_Request;
      Alerts : in out Storage.Store; Result : out Results.Operation_Result;
      Collect : access procedure
        (Reading : out Health.Snapshot; Cost : out Storage.Capacity_Request;
         Status : out Results.Operation_Result) := null;
      Prior_Source : access function (Root, Current : String) return String := null;
      Project_Status : Boolean := False) is
      Bytes : constant String := Document (Value);
      Job : constant String := GNAT.SHA256.Digest (Bytes);
      Owner : constant String := GNAT.SHA256.Digest
        (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode
           (Database.UUIDs.UUID_To_String (Database.UUIDs.Generate_UUID)));
      Settings : Config.Settings;
      Observed : Deployment.Observation;
      DB : aliased S.Store;
      Queue, Local_Queue : aliased Scheduler.Scheduler_Type;
      Item : Context;
      Preferences : O.Snapshot;
      Effective : Policies.Policy_Set;
      View : Health.Report;
      Generation, Fence, Deadline : Seconds := 0;
      Locked, Reserved, Finished : Boolean := False;
      Started : aliased Boolean := False;
      Current_Checks : Health.Snapshot := Checks;
      Request_Cost : S.Capacity_Request := Demand;
      Quality : Integrations.Quality.Adapter;
      Planner : Integrations.Improve.Adapter;
      Runner : Integrations.Runner.Adapter;
      Work : S.Schema.Work_Item;
      Binding : Source_Bindings.Binding;
      Row : S.Stored_Entity;
      Snapshot : Integrations.Runner.Task_Snapshot;
      function Current return Boolean is (Clock in Value.Issued .. Value.Expires - 1);

      procedure Check_Project is
      begin
         O.Read (DB, Value.Project, Preferences, Result);
         if Result.Kind /= Success then return; end if;
         Effective := O.Effective (Preferences, Settings.Production.Global_Mode, Global);
         if not O.Ready (Preferences) or else O.Mode (Preferences) < Config.Supervised
           or else O.Revision (Preferences) /= Value.Revision or else O.Native_Identity (Preferences) /= Value.Native_Id
           or else Effective.Digest /= Value.Policy_SHA256
           or else Effective.Permissions (Policies.Run_Quality_Check) /= Policies.Allowed
           or else (Value.Operation /= Execute_Approved
                    and then Effective.Permissions (Policies.Use_Planning_Model) = Policies.Denied)
           or else (Value.Operation = Execute_Approved
                    and then Effective.Permissions (Policies.Execute_Isolated_Changes) = Policies.Denied)
         then
            Result := Make_Result (Authorization_Required, "supervised project policy or identity differs");
         end if;
      end Check_Project;

      procedure Execute is
      begin
         S.Decoding.Read_Work (DB, To_String (Value.Work_Id), Work, Result);
         if Result.Kind /= Success then return; end if;
         Source_Bindings.Decode (To_String (Work.Owner_Source_Binding), Binding, Result);
         if Result.Kind /= Success then return; end if;
         if Binding.Native_Project /= Value.Native_Id or else Binding.Assessment_Source /= Value.Source then
            Result := Make_Result (Stale_Evidence, "approved source binding changed");
            return;
         end if;
         S.Read (DB, To_String (Value.Work_Id), Row, Result);
         if Result.Kind /= Success then return; end if;
         if Row.Generation /= Value.Work_Generation or else Work.State /= Model.Queued
           or else Work.Work_Id /= Value.Work_Id or else not Identities.Equal (Work.Project, Value.Project)
           or else Work.Planned_Source_Fingerprint /= Value.Source or else Work.Effective_Policy_Digest /= Value.Policy
         then
            Result := Make_Result (Stale_Evidence, "approved queued work changed");
            return;
         end if;
         if Value.Attempt_Base mod Settings.Remediation_Attempts /= 0
           or else Value.Attempt_Base > Positive'Last - Settings.Remediation_Attempts
         then
            Result := Make_Result (Authorization_Required, "invalid signed execution batch");
            return;
         end if;
         Dispatch.Execute_Persisted
           (DB, Runner, To_String (Value.Work_Id), Owner, Clock, Deadline, Settings.Maximum_Task_Seconds,
            Snapshot, Result, Maximum_Attempts => Value.Attempt_Base + Settings.Remediation_Attempts,
            Prior_Source => Prior_Source, Started => Started'Access);
         --  A decoded snapshot alone cannot establish that the worker stopped.
         --  Require the dispatch result produced after committing its observation.
         Finished :=
           (Result.Kind = Success and then Snapshot.State in
              Integrations.Runner.Awaiting_Integration_State | Integrations.Runner.Completed_State)
           or else (Result.Kind = Negative_Result and then Snapshot.State in
                      Integrations.Runner.Failed_State | Integrations.Runner.Blocked_State
                    and then Diagnostic_Strings.To_String (Result.Upstream_Code) = "qm.dispatch.negative")
           or else (Result.Kind = Interrupted and then Snapshot.State = Integrations.Runner.Cancelled_State
                    and then Diagnostic_Strings.To_String (Result.Upstream_Code) = "qm.dispatch.cancelled");
      end Execute;

      procedure Process is
      begin
         if Bytes = "" or else not Production.Hex (Trusted_Key_SHA256) or else not Current then
            Result := Make_Result (Authorization_Required, "missing or expired supervised request");
            return;
         end if;
         Release_Artifacts.Verify_Exact (Grant_Path, Public_Path, Trusted_Key_SHA256, Job, Result);
         if Result.Kind /= Success then return; end if;
         if GNAT.SHA256.Digest (Release_Policy.Read_Regular_File (Config_Path)) /= Value.Config_SHA256 then
            Result := Make_Result (Stale_Evidence, "configuration differs");
            return;
         end if;
         Config.Load_Production (Config_Path, To_String (Value.Deployment_Id), Settings, Result);
         if Result.Kind /= Success then return; end if;
         if Settings.Production.Global_Mode /= Config.Supervised then
            Result := Make_Result (Authorization_Required, "explicit supervised deployment required");
            return;
         end if;
         Deployment.Evidence.Inspect
           (Settings, Evidence_Path, Observed, Result,
            Status_Project => (if Project_Status then Value.Project.Quality_Project_Id else 0));
         if Result.Kind /= Success then return; end if;
         if not Deployment.Accepted (Observed) or else Deployment.Fingerprint (Observed) /= Value.Inspection
           or else GNAT.SHA256.Digest (Release_Policy.Read_Regular_File (Config_Path)) /= Value.Config_SHA256
         then
            Result := Make_Result (Stale_Evidence, "deployment changed");
            return;
         end if;
         if Collect /= null then
            Collect (Current_Checks, Request_Cost, Result);
            if Result.Kind /= Success then return; end if;
            if not Current then
               Result := Make_Result (Stale_Evidence, "grant expired during supervised observation");
               return;
            end if;
         end if;
         S.Open (DB, To_String (Settings.Coordinator_Database), True, Result,
                 Require_Existing => True, Wait_For_Reader => True);
         if Result.Kind /= Success then return; end if;
         if Value.Coordinator /= S.Identity (DB) or else Request_Cost.Model_Id /= Value.Model_Id
           or else Request_Cost.Work /= (if Value.Operation = Execute_Approved then Resources.Estimates.Agent
                                   else Resources.Estimates.Assessment)
           or else not Request_Cost.Scratch.Known or else Request_Cost.Scratch.Value = 0
         then
            Result := Make_Result (Integrity_Error, "coordinator or work demand differs");
            return;
         end if;
         Scheduler.Initialize (Queue);
         Scheduler.Configure (Queue, DB'Unchecked_Access, 1, 1);
         Scheduler.Require_Capacity (Queue);
         Scheduler.Apply_Health (Queue, Alerts, Settings.Production, Current_Checks, View, Result);
         if Result.Kind /= Success or else not View.Mutation then
            if Result.Kind = Success then Result := Make_Result (Not_Ready, "health refused dispatch"); end if;
            return;
         end if;
         Check_Project;
         if Result.Kind /= Success then return; end if;
         Deadline := Clock + Seconds (Settings.Maximum_Task_Seconds) + 300;
         S.Acquire_Exclusive_Lease (DB, "active-coordinator", Owner, Clock, Deadline, Generation, Result);
         if Result.Kind /= Success then return; end if;
         Locked := True;
         if Value.Operation = Assess_And_Plan then
            S.Read (DB, "cycle:" & Job, Row, Result);
            if Result.Kind = Success then
               Result := Make_Result (Not_Ready, "supervised operation already recorded");
               return;
            elsif Result.Kind /= Not_Found then
               return;
            end if;
         end if;
         Request_Cost.Policy := Settings.Production;
         S.Capacity_Lease (DB, S.Reserve_Capacity, Job, Owner, Deadline, Fence, Result, Request_Cost, True);
         if Result.Kind /= Success then return; end if;
         Reserved := True;
         Check_Project;
         if Result.Kind /= Success then return; end if;
         if not Current or else
           not Health.Evaluate (Settings.Production, S.Identity (DB), Clock, Current_Checks).Mutation
         then
            Result := Make_Result (Stale_Evidence, "supervision expired before dispatch");
            return;
         end if;
         Integrations.Runner.Initialize
           (Runner, To_String (Settings.Model_Runner_Executable),
            Evidence_Executable => To_String (Settings.Model_Runner_Evidence_Executable));
         if Value.Operation = Execute_Approved then
            Execute;
            return;
         end if;
         Integrations.Quality.Initialize
           (Quality, To_String (Settings.Ada_Quality_Executable), To_String (Settings.Quality_Database),
            Policy_Path => To_String (Settings.Quality_Policy),
            Assessment_Timeout_Seconds => Settings.Maximum_Task_Seconds);
         Integrations.Improve.Initialize
           (Planner, To_String (Settings.Improve_Executable), To_String (Settings.Improve_Config),
            To_String (Settings.Quality_Database), To_String (Settings.Improve_State));
         Scheduler.Initialize (Local_Queue);
         Scheduler.Configure (Local_Queue, DB'Unchecked_Access, 1, 1);
         Initialize (Item, DB'Unchecked_Access, Local_Queue'Unchecked_Access, Quality, Planner, Runner,
                     Settings.Maximum_Task_Seconds, Settings.Remediation_Attempts);
         Configure_Coordinator_Lease (Item, Owner, Generation, Settings.Maximum_Task_Seconds + 300);
         Item.Supervised_Id := To_Unbounded_String (Job);
         Item.Failed_Run := Value.Failed_Run;
         Item.Resume_Work := Value.Work_Id;
         Item.Resume_Generation := Value.Work_Generation;
         Item.Subject := Value.Project;
         Item.Expected_Source := Value.Source;
         Item.Expected_Policy := Value.Policy;
         Item.Expected_Toolchain := Value.Toolchain;
         Started := True;
         Run_Cycle (Item, To_String (Value.Project.Canonical_Path), False, Result);
         Finished := not Item.Outcome_Unknown;
         Generation := Coordinator_Lease_Generation (Item);
      end Process;

      procedure Cleanup is
         Local : Operation_Result;
      begin
         Scheduler.Shutdown (Local_Queue);
         Scheduler.Shutdown (Queue);
         if Reserved and then (not Started or Finished) then
            S.Capacity_Lease (DB, S.Release_Capacity, Job, Owner, Deadline, Fence, Local);
            if Local.Kind /= Success then Result := Local; end if;
         end if;
         if Locked and then Generation /= 0 and then S.Is_Open (DB) then
            S.Release_Lease (DB, "active-coordinator", Owner, Generation, Local);
            if Local.Kind /= Success then Result := Local; end if;
         end if;
         if S.Is_Open (DB) then
            S.Close (DB, Local);
            if Local.Kind /= Success then Result := Local; end if;
         end if;
      end Cleanup;
   begin
      begin
         Process;
      exception
         when Ada.IO_Exceptions.Data_Error | Ada.IO_Exceptions.Name_Error | Constraint_Error =>
            Result := Make_Result (Integrity_Error, "invalid supervised evidence");
         when others =>
            Result := Make_Result (Execution_Error, "supervised cycle interrupted");
      end;
      Cleanup;
   end Run;
end Quality_Manager.Maintenance.Supervised;
