separate (Quality_Manager.Maintenance)
procedure Execute_Assessment
  (Item    : in out Context;
   Work_Id : String;
   Result  : out Operation_Result) is
   Work       : Quality_Manager.Storage.Stored_Entity;
   Project    : Quality_Manager.Identities.Project_Key;
   Plan       : Assessment_Plan;
   Response   : Quality_Manager.Integrations.JSON_CLI.Response;
   Evidence   : Quality_Manager.Verification.Assessment_Evidence;
   Local      : Operation_Result;
   Selector   : Unbounded_String;
   Can_Continue : Boolean := True;
   Request : Quality_Manager.Verification.Assessment_Request;
   State : Quality_Manager.Model.Work_State := Quality_Manager.Model.Queued;

   procedure Stop_Work
     (From       : Quality_Manager.Model.Work_State;
      Target     : Quality_Manager.Model.Work_State;
      Diagnostic : String) is
   begin
      Transition
        (Item.Database.all, Work_Id, From, Target, "blocked", Diagnostic, "", Result);
      if Result.Kind = Success and then Length (Item.Supervised_Id) > 0 then
         Result := Make_Result (Not_Ready, Diagnostic);
      end if;
   end Stop_Work;
   procedure Load_Queued_Work is
   begin
      Renew_Coordinator_Lease (Item, Result);
      if Result.Kind = Success then
         Quality_Manager.Storage.Read (Item.Database.all, Work_Id, Work, Result);
      end if;
      if Result.Kind /= Success then
         return;
      elsif Work.Kind /= Quality_Manager.Storage.Work_Item_Record then
         Result := Make_Result
           (Invalid_Request, "assessment work is not durably queued", "qm.maintenance.work-state");
      elsif not Pending_Assessment (Work)
      then
         Result := Make_Result
           (Invalid_Request, "assessment work is not durably queued", "qm.maintenance.work-state");
      else
         State := Quality_Manager.Model.Work_State'Value (To_String (Work.State));
         Decode_Work_Project (Work, Project, Result);
      end if;
   end Load_Queued_Work;

   procedure Plan_Assessment is
   begin
      Quality_Manager.Verification.Read_Assessment_Request
        (Item.Database.all, Quality_Manager.Identities.Operation_Identity
           ("maintenance-assessment", Work_Id), Request, Local);
      if Local.Kind = Success then
         if To_String (Request.Work_Id) /= Work_Id
           or else not Quality_Manager.Identities.Equal (Request.Project, Project)
         then
            Result := Make_Result
              (Integrity_Error, "assessment context differs from queued work", "qm.maintenance.assessment-context");
            return;
         end if;
         Selector := Request.Project_Selector;
         Plan := (Request.Candidate_Source, Request.Policy_Fingerprint, Request.Toolchain_Fingerprint);
         Result := Make_Result (Success);
         if State = Quality_Manager.Model.Queued then
            Transition
              (Item.Database.all, Work_Id, State, Quality_Manager.Model.Executing,
               "executing", "original assessment request resumed", "", Result);
            if Result.Kind = Success then State := Quality_Manager.Model.Executing; end if;
         end if;
         return;
      elsif Local.Kind /= Not_Found or else State /= Quality_Manager.Model.Queued then
         Result := Local;
         return;
      end if;
      Selector := To_Unbounded_String
        (Ada.Strings.Fixed.Trim (Positive'Image (Project.Quality_Project_Id), Ada.Strings.Both));
      Quality_Manager.Integrations.Quality.Plan_Check
        (Item.Quality, To_String (Selector), "", False, Response);
      Decode_Plan (Response, Project, Plan, Local);
      if Local.Kind /= Success then
         Stop_Work (Quality_Manager.Model.Queued, Quality_Manager.Model.Blocked, Message (Local));
         Can_Continue := False;
      else
         Transition
           (Item.Database.all, Work_Id, Quality_Manager.Model.Queued, Quality_Manager.Model.Executing,
            "executing", "authoritative assessment dispatched", "", Result);
         if Result.Kind = Success then State := Quality_Manager.Model.Executing; end if;
         Request :=
           (Operation => Quality_Manager.Identities.Operation_Identity ("maintenance-assessment", Work_Id),
            Work_Id => To_Unbounded_String (Work_Id), Project => Project, Project_Selector => Selector,
            Profile => Null_Unbounded_String, Candidate_Source => Plan.Source_Fingerprint,
            Policy_Fingerprint => Plan.Policy_Fingerprint, Toolchain_Fingerprint => Plan.Toolchain_Fingerprint);
      end if;
   end Plan_Assessment;

   function Evidence_Matches return Boolean is
   begin
      if not Evidence.Completed then
         return False;
      elsif Evidence.Project_Id /= Project.Quality_Project_Id then
         return False;
      elsif Evidence.Project_Path /= Project.Canonical_Path then
         return False;
      elsif Evidence.Source_Fingerprint /= Plan.Source_Fingerprint then
         return False;
      elsif Evidence.Policy_Fingerprint /= Plan.Policy_Fingerprint then
         return False;
      else
         return Evidence.Toolchain_Fingerprint = Plan.Toolchain_Fingerprint;
      end if;
   end Evidence_Matches;

   procedure Establish_Evidence is
      Lease : aliased Quality_Manager.Storage.Assessment_Lease :=
        (Item.Lease_Owner, Item.Lease_Generation, Item.Lease_Seconds);
   begin
      Item.Outcome_Unknown := True;
      Quality_Manager.Verification.Establish_Assessment
        (Item.Database.all, Item.Quality, Request, Evidence, Local,
         (if Length (Item.Supervised_Id) > 0 then Lease'Access else null));
      Item.Lease_Generation := Lease.Generation;
      Item.Outcome_Unknown := Local.Kind in Temporarily_Unavailable | Not_Ready | Interrupted | Execution_Error;
      if Local.Kind /= Success then
         if Local.Kind in Temporarily_Unavailable | Not_Ready | Interrupted | Execution_Error then
            Result := Local;
         else
            Stop_Work (State, Quality_Manager.Model.Needs_Intervention, Message (Local));
         end if;
         Can_Continue := False;
      elsif not Evidence_Matches then
         Stop_Work
           (State, Quality_Manager.Model.Inconclusive,
            "assessment evidence is unfinished, stale, or mismatched");
         Can_Continue := False;
      end if;
   end Establish_Evidence;

   procedure Persist_Observation is
   begin
      Quality_Manager.Storage.Records.Save
        (Item.Database.all,
         Quality_Manager.Storage.Schema.Project'
           (Key => Project,
            Enabled => True,
            Last_Assessment_Run => Evidence.Assessment_Id,
            Last_Source_Fingerprint => Evidence.Source_Fingerprint),
         Result);
      if Result.Kind = Success and then not Evidence.Complete then
         Stop_Work
           (State, Quality_Manager.Model.Inconclusive,
            "assessment evidence is incomplete");
         Can_Continue := False;
      end if;
   end Persist_Observation;

   procedure Plan_Remediation is
   begin
      if Evidence.Violations = 0 then
         return;
      end if;
      Item.Outcome_Unknown := True;
      Quality_Manager.Planning.Generate_Or_Reconcile
        (Item.Database.all, Item.Planner, Project, Positive (Evidence.Assessment_Id),
         To_String (Evidence.Source_Fingerprint), To_String (Evidence.Policy_Fingerprint),
         Quality_Manager.Model.Maintenance, Work_Id, Local);
      Item.Outcome_Unknown := Local.Kind in Temporarily_Unavailable | Not_Ready | Interrupted | Execution_Error;
      if Local.Kind /= Success then
         Result := (if Length (Item.Supervised_Id) > 0 then Local else Make_Result (Success));
      end if;
   end Plan_Remediation;

   procedure Finalize_Observation is
      Assessment : constant String := "assessment:" & Natural'Image (Evidence.Assessment_Id);
      procedure Advance
        (From, Target : Quality_Manager.Model.Work_State; Phase, Diagnostic : String) is
      begin
         if Result.Kind = Success and then State = From then
            Transition (Item.Database.all, Work_Id, From, Target, Phase, Diagnostic, Assessment, Result);
            if Result.Kind = Success then State := Target; end if;
         end if;
      end Advance;
   begin
      Advance
        (Quality_Manager.Model.Executing,
         Quality_Manager.Model.Awaiting_Assessment, "measured",
         "assessment completed");
      if Result.Kind = Success and then State = Quality_Manager.Model.Awaiting_Assessment then
         Plan_Remediation;
      end if;
      Advance
        (Quality_Manager.Model.Awaiting_Assessment, Quality_Manager.Model.Verifying,
         "verifying", "authoritative assessment evidence adopted");
      Advance
        (Quality_Manager.Model.Verifying, Quality_Manager.Model.Verified, "verified",
         (if Evidence.Violations = 0 then "quality observation is healthy"
          else "quality observation completed with actionable violations"));
   end Finalize_Observation;
begin
   Load_Queued_Work;
   if Result.Kind /= Success or else not Can_Continue then
      return;
   end if;
   Plan_Assessment;
   if Result.Kind /= Success or else not Can_Continue then
      return;
   end if;
   if Length (Item.Supervised_Id) > 0 and then
     (not Quality_Manager.Identities.Equal (Project, Item.Subject)
      or else Plan.Source_Fingerprint /= Item.Expected_Source
      or else Plan.Policy_Fingerprint /= Item.Expected_Policy
      or else Plan.Toolchain_Fingerprint /= Item.Expected_Toolchain)
   then
      Stop_Work (State, Quality_Manager.Model.Needs_Intervention, "signed assessment plan changed");
      if Result.Kind = Success then Result := Make_Result (Stale_Evidence); end if;
      return;
   end if;
   Establish_Evidence;
   if Result.Kind /= Success or else not Can_Continue then
      return;
   end if;
   Persist_Observation;
   if Result.Kind /= Success or else not Can_Continue then
      return;
   end if;
   Finalize_Observation;
end Execute_Assessment;
