with Ada.Strings.Unbounded;
with Quality_Manager.Config;
with Quality_Manager.Deployment.Evidence;
with Quality_Manager.Integrations.Quality;
with Quality_Manager.Policies;
with Quality_Manager.Project_Onboarding;
with Quality_Manager.Storage;
with Ada.Calendar.Conversions;
with Ada.Command_Line;
with Ada.Text_IO;
with Interfaces;
with Quality_Manager.Native_Workflows;
with Quality_Manager.Results;

--  Export and consume exact workflow intents without signing or selecting operator authority.
procedure QM_Workflow_Plan is
   package C renames Ada.Command_Line;
   package N renames Quality_Manager.Native_Workflows;
   package R renames Quality_Manager.Results;
   use type R.Result_Kind;
   Value : N.Plan;
   Result : R.Operation_Result;

   procedure Register is
      package Q renames Quality_Manager.Integrations.Quality;
      package S renames Quality_Manager.Storage;
      package O renames Quality_Manager.Project_Onboarding;
      package D renames Quality_Manager.Deployment;
      use Ada.Strings.Unbounded;
      Settings : Quality_Manager.Config.Settings;
      Observed : D.Observation;
      Owner : Q.Adapter;
      Projects : Q.Project_Vectors.Vector;
      Store : S.Store;
      Saved : O.Snapshot;
      Closed : R.Operation_Result;
   begin
      Quality_Manager.Config.Load_Production (C.Argument (4), C.Argument (5), Settings, Result);
      if Result.Kind /= R.Success then return; end if;
      D.Evidence.Inspect (Settings, C.Argument (6), Observed, Result);
      if Result.Kind /= R.Success then return; end if;
      if not D.Accepted (Observed) then
         Result := R.Make_Result (R.Not_Ready, "deployment inspection refused");
         return;
      end if;
      Q.Initialize (Owner, To_String (Settings.Ada_Quality_Executable), To_String (Settings.Quality_Database),
                    Policy_Path => To_String (Settings.Quality_Policy));
      Q.Discover_Eligible (Owner, C.Argument (8), C.Argument (7), Projects, Result);
      if Result.Kind /= R.Success then return; end if;
      for Project of Projects loop
         if Project.Canonical_Path = C.Argument (8) then
            N.Prepare (C.Argument (2), C.Argument (3), Value, Result);
            if Result.Kind /= R.Success then return; end if;
            S.Open (Store, To_String (Settings.Coordinator_Database), True, Result, Require_Existing => True);
            if Result.Kind /= R.Success then return; end if;
            O.Register (Store, Project, Value, "native-onboarding:" & N.Fingerprint (Value),
                        Settings.Production.Global_Mode, Quality_Manager.Policies.Initial_Maximum, Saved, Result);
            S.Close (Store, Closed);
            if Closed.Kind /= R.Success then Result := Closed; end if;
            return;
         end if;
      end loop;
      Result := R.Make_Result (R.Not_Found, "project is not eligible in the inspected registry");
   end Register;
begin
   C.Set_Exit_Status (C.Failure);
   if C.Argument_Count = 3 and then C.Argument (1) = "prepare" then
      N.Prepare (C.Argument (2), C.Argument (3), Value, Result);
   elsif C.Argument_Count = 8 and then C.Argument (1) = "register" then
      Register;
   elsif (C.Argument_Count = 3 and then C.Argument (1) = "check")
     or else (C.Argument_Count = 4 and then C.Argument (1) = "apply")
   then
      N.Load (C.Argument (2), C.Argument (3), Value, Result);
      if Result.Kind = R.Success and then C.Argument (1) = "apply" then
         N.Apply (Value, C.Argument (4),
                  Interfaces.Unsigned_64 (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)), Result);
      end if;
   else
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        "usage: qm_workflow_plan prepare REQUEST POLICY | check PLAN POLICY | apply PLAN POLICY GRANT");
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        "       qm_workflow_plan register REQUEST POLICY CONFIG DEPLOYMENT EVIDENCE QUALITY_UUID PROJECT_ROOT");
      return;
   end if;
   if Result.Kind /= R.Success or else not N.Ready (Value) then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Result.Kind'Image & " " & R.Message (Result));
      return;
   end if;
   if C.Argument (1) = "prepare" then
      Ada.Text_IO.Put_Line (N.Encode (Value));
   else
      Ada.Text_IO.Put_Line (N.Fingerprint (Value));
   end if;
   C.Set_Exit_Status (C.Success);
end QM_Workflow_Plan;
