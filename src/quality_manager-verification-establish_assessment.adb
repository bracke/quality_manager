with GNAT.OS_Lib;
with Quality_Manager.Integrations.Quality.Operations;
with Quality_Manager.Integrations.Processes;

separate (Quality_Manager.Verification)
procedure Establish_Assessment
     (Store    : in out Quality_Manager.Storage.Store;
      Quality  : Quality_Manager.Integrations.Quality.Adapter;
      Request  : Assessment_Request;
      Evidence : out Assessment_Evidence;
      Result   : out Operation_Result;
      Lease    : access Quality_Manager.Storage.Assessment_Lease := null) is
      Item      : Quality_Manager.Storage.Stored_Entity;
      State     : Quality_Manager.Journal.Journal_State := Quality_Manager.Journal.Prepared;
      Response  : Quality_Manager.Integrations.JSON_CLI.Response;
      Run       : Natural := 0;
      Pending   : constant String := "assessment:pending:" & Number (Request.Operation);
      package Durable renames Quality_Manager.Integrations.Quality.Operations;
      use type Durable.Operation_State;
      Bound : Durable.Binding;
      Receipt : Durable.Snapshot;
      Legacy : Boolean := False;
      Caller : constant String :=
        "qm:" & Quality_Manager.Storage.Identity (Store) & ":assessment:" & Number (Request.Operation);
      Worker : constant String :=
        "qm:" & Quality_Manager.Storage.Identity (Store) & ":worker:" & Ada.Strings.Fixed.Trim
          (Integer'Image (GNAT.OS_Lib.Pid_To_Integer (GNAT.OS_Lib.Current_Process_Id)), Ada.Strings.Both);
      Intent : constant String := Assessment_Intent (Request);
      Attempt : constant String := "qm:" & Number (Request.Operation) & ":" & Intent;

      function Journal_Field (Name : String) return String is (Journal_Value (Item, Name));

      function Binding_Matches return Boolean is
        (Durable.Matches
           (Bound, Request.Project, Caller, Attempt, To_String (Request.Candidate_Source),
            To_String (Request.Policy_Fingerprint), To_String (Request.Toolchain_Fingerprint)));

      function Request_Is_Valid return Boolean is
        (Request.Operation /= 0
         and then Length (Request.Work_Id) > 0
         and then Length (Request.Project.Quality_Database_Id) > 0
         and then Length (Request.Project.Canonical_Path) > 0
         and then Length (Request.Project_Selector) > 0
         and then (To_String (Request.Project_Selector) =
                     Ada.Strings.Fixed.Trim (Request.Project.Quality_Project_Id'Image, Ada.Strings.Both)
                   or else Request.Project_Selector = Request.Project.Canonical_Path)
         and then Length (Request.Candidate_Source) > 0
         and then Length (Request.Policy_Fingerprint) > 0
         and then Length (Request.Toolchain_Fingerprint) > 0);

      procedure Prepare_Intent (Failed : out Boolean) is
      begin
         Failed := False;
         Read_Journal (Store, Request.Operation, Item, State, Result);
         if Result.Kind = Success then
            if Journal_Field ("intent") /= Intent or else not Has_Intent (Item, Intent, Pending) then
               Result := Make_Result
                 (Integrity_Error, "assessment operation identity has another intent", "qm.verify.assessment-intent");
               Failed := True;
            end if;
         elsif Result.Kind = Not_Found then
            Durable.Capabilities (Quality, Result);
            if Result.Kind /= Success then Failed := True; return; end if;
            Durable.Bind_Request
              (Quality, Request.Project.Quality_Project_Id, Caller, Attempt,
               To_String (Request.Profile), Bound, Result);
            if Result.Kind /= Success then Failed := True; return; end if;
            if not Binding_Matches then
               Result := Make_Result
                 (Stale_Evidence, "producer request differs from the assessment intent",
                  "qm.verify.assessment-binding");
               Failed := True;
               return;
            end if;
            Quality_Manager.Storage.Prepare_Operation
              (Store, Request.Operation, "authoritative-assessment-v2", Intent, Pending, Result,
               Request_Binding => Durable.Encoded (Bound), Request_Context => Assessment_Context (Request));
            Failed := Result.Kind /= Success;
            State := Quality_Manager.Journal.Prepared;
            if not Failed then Read_Journal (Store, Request.Operation, Item, State, Result); end if;
            Failed := Result.Kind /= Success;
         else
            Failed := True;
         end if;
      end Prepare_Intent;

      procedure Read_Binding (Failed : out Boolean) is
         Encoded : Unbounded_String;
         Context : Unbounded_String;
         Kind : constant String := Journal_Field ("kind");
      begin
         Failed := False;
         Legacy := Journal_Field ("request_binding") = "" and then Kind in "assessment" | "authoritative-assessment";
         if Legacy then return; end if;
         if Kind /= "authoritative-assessment-v2" then
            Result := Make_Result (Integrity_Error, "unknown assessment journal contract", "qm.verify.assessment-kind");
         else
            Quality_Manager.Storage.Read_Operation_Binding
              (Store, Request.Operation, Quality_Manager.Storage.Producer_Request, Encoded, Result);
            if Result.Kind /= Success then Failed := True; return; end if;
            Durable.Decode_Request (To_String (Encoded), Bound, Result);
            if Result.Kind = Success and then not Binding_Matches then
               Result := Make_Result
                 (Integrity_Error, "persisted producer request differs from intent", "qm.verify.assessment-binding");
            end if;
            if Result.Kind = Success then
               Quality_Manager.Storage.Read_Operation_Binding
                 (Store, Request.Operation, Quality_Manager.Storage.Caller_Context, Context, Result);
               if Result.Kind = Success and then To_String (Context) /= Assessment_Context (Request) then
                  Result := Make_Result
                    (Integrity_Error, "persisted caller context differs from intent", "qm.verify.assessment-context");
               end if;
            end if;
         end if;
         Failed := Result.Kind /= Success;
      end Read_Binding;

      procedure Obtain_Legacy_Response (Failed : out Boolean) is
      begin
         Failed := False;
         case State is
            when Quality_Manager.Journal.Invoking =>
               Quality_Manager.Storage.Advance_Operation
                 (Store, Request.Operation, State, Quality_Manager.Journal.Needs_Intervention,
                  Pending, "Ada Quality cannot reconcile an interrupted check by operation identity", Result);
               if Result.Kind = Success then
                  Result := Make_Result
                    (Authorization_Required, "interrupted assessment requires explicit reconciliation",
                     "qm.verify.assessment-ambiguous");
               end if;
               Failed := True;
            when Quality_Manager.Journal.Reconciling | Quality_Manager.Journal.Committed =>
               Run := Assessment_External_Id (Item);
               if Run = 0 then
                  Result := Make_Result
                    (Integrity_Error, "assessment journal has no durable run identity", "qm.verify.assessment-run");
                  Failed := True;
               else
                  Quality_Manager.Integrations.Quality.Read_Assessment (Quality, Positive (Run), Response);
               end if;
            when Quality_Manager.Journal.Prepared =>
               Result := Make_Result
                 (Authorization_Required, "legacy assessment has no immutable producer request",
                  "qm.verify.assessment-legacy");
               Failed := True;
            when others =>
               Result := Make_Result
                 (Authorization_Required,
                  "assessment operation is terminally blocked",
                  "qm.verify.assessment-terminal");
               Failed := True;
         end case;
      end Obtain_Legacy_Response;

      procedure Resolve_Producer is
      begin
         Durable.Lookup (Quality, Bound, Receipt, Result);
         if Result.Kind /= Success then return; end if;
         if State in Quality_Manager.Journal.Reconciling | Quality_Manager.Journal.Committed then
            if Receipt.State /= Durable.Completed_State or else Receipt.Run /= Assessment_External_Id (Item) then
               Result := Make_Result
                 (Integrity_Error, "adopted assessment differs from producer receipt", "qm.verify.assessment-run");
            end if;
            return;
         end if;
         case Receipt.State is
            when Durable.Absent_State =>
               Durable.Execute (Quality, Bound, Worker, To_String (Request.Profile), False, Receipt, Result);
            when Durable.Prepared_State | Durable.Running_State |
              Durable.Interrupted_State | Durable.Recovering_State =>
               Durable.Execute (Quality, Bound, Worker, To_String (Request.Profile), True, Receipt, Result);
            when others => null;
         end case;
      end Resolve_Producer;

      procedure Obtain_Durable_Response (Failed : out Boolean) is
      begin
         Failed := True;
         if not Quality_Manager.Integrations.Processes.Fence_Allows_Execution then
            Result := Make_Result
              (Interrupted, "assessment ownership ended before invocation", "qm.verify.assessment-fence");
            return;
         end if;
         if State = Quality_Manager.Journal.Prepared then
            Quality_Manager.Storage.Advance_Operation
              (Store, Request.Operation, State, Quality_Manager.Journal.Invoking, Pending, "", Result);
            if Result.Kind /= Success then return; end if;
            State := Quality_Manager.Journal.Invoking;
         elsif State not in Quality_Manager.Journal.Invoking |
           Quality_Manager.Journal.Reconciling | Quality_Manager.Journal.Committed
         then
            Result := Make_Result
              (Authorization_Required, "assessment operation is terminally blocked", "qm.verify.assessment-terminal");
            return;
         end if;
         if Lease /= null and then State = Quality_Manager.Journal.Invoking then
            declare
               Guard : Operation_Result;
            begin
               Quality_Manager.Storage.With_Assessment_Reservation
                 (Store, Request.Project, To_String (Request.Work_Id), Request.Operation,
                  Lease.all, Resolve_Producer'Access, Guard);
               if Guard.Kind /= Success then
                  Result := Make_Result (Interrupted, Message (Guard), "qm.verify.assessment-reservation");
                  return;
               end if;
            end;
         else
            Resolve_Producer;
         end if;
         if Result.Kind /= Success then return; end if;
         case Receipt.State is
            when Durable.Completed_State =>
               Run := Receipt.Run;
               Quality_Manager.Integrations.Quality.Read_Assessment (Quality, Positive (Run), Response);
               Failed := False;
            when Durable.Failed_State =>
               Result := Make_Result
                 (Execution_Error, "producer assessment failed", "qm.verify.assessment-failed");
            when Durable.Cancelled_State =>
               Result := Make_Result
                 (Interrupted, "producer assessment was cancelled", "qm.verify.assessment-cancelled");
            when others =>
               Result := Make_Result
                 (Not_Ready, "producer assessment is still pending", "qm.verify.assessment-pending");
         end case;
      end Obtain_Durable_Response;

      function Evidence_Matches return Boolean is
        (Evidence.Assessment_Id = Run and then Evidence.Project_Id = Request.Project.Quality_Project_Id
         and then Evidence.Project_Path = Request.Project.Canonical_Path
         and then Evidence.Source_Fingerprint = Request.Candidate_Source
         and then Evidence.Policy_Fingerprint = Request.Policy_Fingerprint
         and then Evidence.Toolchain_Fingerprint = Request.Toolchain_Fingerprint
         and then Evidence.Completed);

      procedure Commit_Assessment is
         External_Id : constant String := "assessment:" & Ada.Strings.Fixed.Trim
           (Natural'Image (Evidence.Assessment_Id), Ada.Strings.Both);
      begin
         if State = Quality_Manager.Journal.Invoking then
            Quality_Manager.Storage.Advance_Operation
              (Store, Request.Operation, State, Quality_Manager.Journal.Reconciling,
               External_Id, "completed assessment observed", Result);
            if Result.Kind /= Success then
               return;
            end if;
            State := Quality_Manager.Journal.Reconciling;
         end if;
         if State = Quality_Manager.Journal.Reconciling then
            Quality_Manager.Storage.Advance_Operation
              (Store, Request.Operation, State, Quality_Manager.Journal.Committed,
               External_Id, "assessment adopted", Result);
         end if;
      end Commit_Assessment;

      Failed : Boolean;
   begin
      Evidence := (others => <>);
      if not Request_Is_Valid then
         Result := Make_Result
           (Invalid_Request, "assessment request is incomplete", "qm.verify.assessment-request");
         return;
      end if;
      Prepare_Intent (Failed);
      if Failed then
         return;
      end if;
      Read_Binding (Failed);
      if Failed then return; end if;
      if Legacy then Obtain_Legacy_Response (Failed); else Obtain_Durable_Response (Failed); end if;
      if Failed then
         return;
      end if;

      Decode_Assessment (Response, Evidence, Result);
      if Result.Kind /= Success or else Evidence.Assessment_Id = 0 then
         return;
      end if;
      if not Evidence_Matches then
         Evidence := (others => <>);
         Result := Make_Result
           (Stale_Evidence, "assessment report does not match the durable request", "qm.verify.assessment-evidence");
         return;
      end if;
      Commit_Assessment;
   end Establish_Assessment;
