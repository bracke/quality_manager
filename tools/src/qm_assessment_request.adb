with Ada.Calendar.Conversions;
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Interfaces;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Quality_Manager.Config;
with Quality_Manager.Deployment.Evidence;
with Quality_Manager.Identities;
with Quality_Manager.Verification;
with Quality_Manager.Integrations.JSON_CLI;
with Quality_Manager.Integrations.Quality;
with Quality_Manager.Maintenance.Supervised;
with Quality_Manager.Policies;
with Quality_Manager.Project_Onboarding;
with Quality_Manager.Release_Policy;
with Quality_Manager.Results;
with Quality_Manager.Storage;

--  Export a reviewable assessment request. This reader holds no signing or execution authority.
procedure QM_Assessment_Request is
   package C renames Ada.Command_Line;
   package D renames Jsonlib.Documents;
   package Q renames Quality_Manager.Integrations.Quality;
   package M renames Quality_Manager.Maintenance.Supervised;
   package O renames Quality_Manager.Project_Onboarding;
   package P renames Quality_Manager.Policies;
   package R renames Quality_Manager.Results;
   package S renames Quality_Manager.Storage;
   subtype Seconds is Interfaces.Unsigned_64;
   use type Seconds;
   use type R.Result_Kind;
   use type P.Permission;
   use type Quality_Manager.Config.Project_Mode;
   use type D.Value_Kind;
   Settings : Quality_Manager.Config.Settings;
   Inspection : Quality_Manager.Deployment.Observation;
   Owner : Q.Adapter;
   Projects : Q.Project_Vectors.Vector;
   Job : M.Request;
   Store : S.Store;
   Preferences : O.Snapshot;
   Effective : P.Policy_Set;
   Status, Closed : R.Operation_Result;
   Refused : exception;

   procedure Require (Ok : Boolean; Reason : String) is
   begin
      if not Ok then raise Refused with Reason; end if;
   end Require;

   procedure Check is
   begin
      Require (Status.Kind = R.Success, R.Message (Status));
   end Check;

   function Config_Hash return String is
     (GNAT.SHA256.Digest (Quality_Manager.Release_Policy.Read_Regular_File (C.Argument (1))));

   procedure Inspect_Failed_Assessment is
      package I renames Quality_Manager.Identities;
      package V renames Quality_Manager.Verification;
      Original : V.Assessment_Request;
      Row : S.Stored_Entity;
   begin
      --  Failure reconciliation closes an existing invocation even if the checkout has advanced.
      S.Read (Store, To_String (Job.Work_Id), Row, Status);
      Check;
      Require (Row.State = "EXECUTING" and then Row.Generation = Job.Work_Generation,
               "failed assessment work state or generation differs");
      V.Read_Assessment_Request
        (Store, I.Operation_Identity ("maintenance-assessment", To_String (Job.Work_Id)), Original, Status);
      Check;
      Require (Original.Work_Id = Job.Work_Id and then I.Equal (Original.Project, Job.Project),
               "failed assessment belongs to different work or project");
      Job.Source := Original.Candidate_Source;
      Job.Policy := Original.Policy_Fingerprint;
      Job.Toolchain := Original.Toolchain_Fingerprint;
   end Inspect_Failed_Assessment;

   procedure Inspect_Source is
      Reply : Quality_Manager.Integrations.JSON_CLI.Response;
      Doc : D.Document;
      Error : Jsonlib.Errors.Error_Info;
      Rows, Row : D.Node;
      function Get (Name : String) return M.Text is
         Field : constant D.Node := Doc.Member (Row, Name);
      begin
         Require (D.Is_Present (Field) and then Doc.Kind (Field) = D.String_Value,
                  "missing assessment field " & Name);
         return To_Unbounded_String (Doc.As_String (Field));
      end Get;
   begin
      Q.Plan_Check (Owner, Ada.Strings.Fixed.Trim (Job.Project.Quality_Project_Id'Image, Ada.Strings.Both),
                    "", False, Reply);
      Require (Reply.Status.Kind = R.Success, R.Message (Reply.Status));
      Jsonlib.Parsers.Parse
        (To_String (Reply.Document), Doc, Error,
         (Max_Depth => 32, Max_Length => 4 * 1_024 * 1_024, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error) and then Doc.Kind (Doc.Root) = D.Object_Value
               and then Doc.Has_Member (Doc.Root, "projects"), "missing assessment plan");
      Rows := Doc.Member (Doc.Root, "projects");
      Require (Doc.Kind (Rows) = D.Array_Value and then Doc.Length (Rows) = 1, "ambiguous assessment plan");
      Row := Doc.Element (Rows, 1);
      Require (Doc.Kind (Row) = D.Object_Value and then Doc.Has_Member (Row, "project_id")
               and then Doc.Kind (Doc.Member (Row, "project_id")) = D.Integer_Value
               and then Doc.As_Integer (Doc.Member (Row, "project_id")) =
                 Long_Long_Integer (Job.Project.Quality_Project_Id)
               and then Get ("path") = Job.Project.Canonical_Path and then Get ("action") = "assess",
               "assessment project or action differs");
      Job.Source := Get ("source_fingerprint");
      Job.Policy := Get ("policy_fingerprint");
      Job.Toolchain := Get ("toolchain_fingerprint");
   end Inspect_Source;

   procedure Export is
      Doc : D.Document;
      procedure Text (Key, Data : String) is
      begin
         Doc.Set_Member (Doc.Root, Key, Doc.New_String (Data));
      end Text;
      procedure Number (Key : String; Data : Seconds) is
      begin
         Doc.Set_Member (Doc.Root, Key, Doc.New_Integer (Long_Long_Integer (Data)));
      end Number;
   begin
      Job.Issued := Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
      Job.Expires := Job.Issued + M.Assessment_Grant_Seconds;
      Require (M.Document (Job) /= "", "incomplete operation identity");
      Doc.Set_Root (Doc.New_Object);
      Number ("schema_version", 1);
      Text ("kind", "supervised-request");
      if Job.Work_Generation > 0 then
         if Job.Failed_Run > 0 then
            Text ("action", "reconcile-failure");
            Number ("run", Seconds (Job.Failed_Run));
         else
            Text ("action", "resume-planning");
         end if;
         Text ("work", To_String (Job.Work_Id));
         Number ("generation", Job.Work_Generation);
      else
         Text ("action", "assess-and-plan");
      end if;
      Text ("database", To_String (Job.Project.Quality_Database_Id));
      Number ("project", Seconds (Job.Project.Quality_Project_Id));
      Text ("path", To_String (Job.Project.Canonical_Path));
      Text ("native", To_String (Job.Native_Id));
      Text ("coordinator", To_String (Job.Coordinator));
      Text ("deployment", To_String (Job.Deployment_Id));
      Text ("config_sha256", To_String (Job.Config_SHA256));
      Text ("inspection", To_String (Job.Inspection));
      Text ("effective_policy", To_String (Job.Policy_SHA256));
      Text ("source", To_String (Job.Source));
      Text ("policy", To_String (Job.Policy));
      Text ("toolchain", To_String (Job.Toolchain));
      Number ("revision", Job.Revision);
      Number ("issued", Job.Issued);
      Number ("expires", Job.Expires);
      Ada.Text_IO.Put_Line (Jsonlib.Serializers.To_String (Doc));
      Ada.Text_IO.Put (M.Document (Job));
   end Export;
begin
   C.Set_Exit_Status (C.Failure);
   Require (C.Argument_Count in 5 | 7 .. 8,
            "usage: qm_assessment_request CONFIG DEPLOYMENT EVIDENCE QUALITY_UUID PROJECT_ROOT" &
            " [WORK GENERATION [FAILED_RUN]]");
   if C.Argument_Count >= 7 then
      Job.Operation := (if C.Argument_Count = 8 then M.Reconcile_Failure else M.Resume_Planning);
      if C.Argument_Count = 8 then Job.Failed_Run := Positive'Value (C.Argument (8)); end if;
      Job.Work_Id := To_Unbounded_String (C.Argument (6));
      Job.Work_Generation := Seconds'Value (C.Argument (7));
   end if;
   Job.Config_SHA256 := To_Unbounded_String (Config_Hash);
   Quality_Manager.Config.Load_Production (C.Argument (1), C.Argument (2), Settings, Status);
   Check;
   Require (Settings.Production.Global_Mode = Quality_Manager.Config.Supervised, "supervised configuration required");
   Job.Deployment_Id := Settings.Production.Deployment_Identity;
   Quality_Manager.Deployment.Evidence.Inspect (Settings, C.Argument (3), Inspection, Status);
   Check;
   Require (Quality_Manager.Deployment.Accepted (Inspection), "inspection refused");
   Job.Inspection := To_Unbounded_String (Quality_Manager.Deployment.Fingerprint (Inspection));
   Q.Initialize (Owner, To_String (Settings.Ada_Quality_Executable), To_String (Settings.Quality_Database),
                 Policy_Path => To_String (Settings.Quality_Policy));
   Q.Discover_Eligible (Owner, C.Argument (5), C.Argument (4), Projects, Status);
   Check;
   for Project of Projects loop
      if Project.Canonical_Path = C.Argument (5) then
         Job.Project := Project;
         exit;
      end if;
   end loop;
   Require (Job.Project.Canonical_Path = C.Argument (5), "registered project is not eligible");
   S.Open (Store, To_String (Settings.Coordinator_Database), False, Status, Require_Existing => True);
   Check;
   Job.Coordinator := To_Unbounded_String (S.Identity (Store));
   O.Read (Store, Job.Project, Preferences, Status);
   Check;
   if C.Argument_Count = 8 then Inspect_Failed_Assessment; end if;
   S.Close (Store, Closed);
   Require (Closed.Kind = R.Success and then O.Ready (Preferences)
            and then O.Mode (Preferences) = Quality_Manager.Config.Supervised, "supervised onboarding required");
   Effective := O.Effective (Preferences, Settings.Production.Global_Mode, P.Initial_Maximum);
   Require (Effective.Permissions (P.Run_Quality_Check) = P.Allowed
            and then Effective.Permissions (P.Use_Planning_Model) /= P.Denied, "assessment or planning denied");
   Job.Revision := O.Revision (Preferences);
   Job.Native_Id := To_Unbounded_String (O.Native_Identity (Preferences));
   Job.Policy_SHA256 := Effective.Digest;
   if C.Argument_Count /= 8 then Inspect_Source; end if;
   Require (Config_Hash = Job.Config_SHA256, "configuration changed");
   Export;
   C.Set_Exit_Status (C.Success);
exception
   when Error : others =>
      if S.Is_Open (Store) then S.Close (Store, Closed); end if;
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Message (Error));
      C.Set_Exit_Status (C.Failure);
end QM_Assessment_Request;
