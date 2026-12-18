with Ada.Strings.Fixed;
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
      use type Quality_Manager.Config.Project_Mode;
      use type Interfaces.Unsigned_64;
      Supervise : constant Boolean := C.Argument (1) = "supervise-assessments";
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
      if Supervise and then Settings.Production.Global_Mode /= Quality_Manager.Config.Supervised then
         Result := R.Make_Result (R.Authorization_Required, "supervised deployment required");
         return;
      end if;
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
            if Supervise then
               O.Read (Store, Project, Saved, Result);
            end if;
            if Result.Kind = R.Success then
               O.Register (Store, Project, Value, "native-onboarding:" & N.Fingerprint (Value),
                           Settings.Production.Global_Mode, Quality_Manager.Policies.Initial_Maximum, Saved, Result);
            end if;
            if Result.Kind = R.Success and then Supervise then
               declare
                  Requested : O.Preferences :=
                    (Mode => O.Mode (Saved),
                     Permissions => O.Effective (Saved, Quality_Manager.Config.Observe,
                                                  Quality_Manager.Policies.Initial_Maximum).Permissions);
                  Revision : constant Interfaces.Unsigned_64 := O.Revision (Saved);
               begin
                  if C.Argument (9) /= Ada.Strings.Fixed.Trim (Revision'Image, Ada.Strings.Both)
                    or else Requested.Mode /= Quality_Manager.Config.Observe
                  then
                     Result := R.Make_Result (R.Stale_Evidence, "expected current observe revision");
                  else
                     Requested.Mode := Quality_Manager.Config.Supervised;
                     O.Update (Store, Project, Revision, Requested,
                               "supervise-assessments:" & N.Fingerprint (Value) & ":" & C.Argument (9),
                               Settings.Production.Global_Mode, Quality_Manager.Policies.Initial_Maximum,
                               Saved, Result);
                     if Result.Kind = R.Success and then (O.Mode (Saved) /= Requested.Mode
                                                          or else O.Revision (Saved) /= Revision + 1)
                     then
                        Result := R.Make_Result (R.Integrity_Error, "unexpected supervised revision");
                     end if;
                  end if;
               end;
            end if;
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
   elsif (C.Argument_Count = 8 and then C.Argument (1) = "register")
     or else (C.Argument_Count = 9 and then C.Argument (1) = "supervise-assessments")
   then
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
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        "supervise-assessments REQUEST POLICY CONFIG ID EVIDENCE QUALITY_UUID ROOT REVISION");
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
