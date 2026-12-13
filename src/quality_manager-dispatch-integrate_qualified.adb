with GNAT.SHA256;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Integrations.Processes;

separate (Quality_Manager.Dispatch)
procedure Integrate_Qualified
  (Store : in out Quality_Manager.Storage.Store; Runner : Quality_Manager.Integrations.Runner.Adapter;
   Context : Quality_Manager.Integration_Contexts.Context; Now : Interfaces.Unsigned_64;
   Outcome : out Quality_Manager.Integrations.Runner.Qualified_Outcome; Result : out Operation_Result) is
   package C renames Quality_Manager.Integration_Contracts;
   package Native renames Quality_Manager.Integrations.Runner;
   package S renames Quality_Manager.Storage;
   use Quality_Manager.Identities;
   use type Native.Verification_State;
   use type Quality_Manager.Integrations.Processes.Cancellation_Check;
   Operation : constant String := To_String (Context.Native (C.Integration_Operation));
   Journal_Operation : constant Operation_Id := Operation_Identity ("qualified-native-integration-v1", Operation);
   Claim : constant String := C.Encode_Claim (Context.Native);
   Context_Digest : constant String := GNAT.SHA256.Digest (Quality_Manager.Integration_Contexts.Encode (Context));
   Intent : constant String := Canonical_Digest
     ([Text_Value ("qm-qualified-native-integration-v1"), Text_Value (C.Request_Digest (Context.Native)),
       Text_Value (To_String (Context.Work_Id)), Text_Value (Context_Digest)]);
   Journal_Item : S.Stored_Entity;
   State : Quality_Manager.Journal.Journal_State := Quality_Manager.Journal.Prepared;
   Response : Quality_Manager.Integrations.JSON_CLI.Response;
   Retained, Bound, Caller : Unbounded_String;
   Has_Outcome : Boolean := False;

   procedure Load_Journal is
   begin
      Read_Journal (Store, Journal_Operation, Journal_Item, State, Result);
      if Result.Kind = Not_Found then
         S.Prepare_Qualified_Integration (Store, Quality_Manager.Integration_Contexts.Encode (Context), Now, Result);
         if Result.Kind /= Success then return; end if;
         S.Prepare_Operation (Store, Journal_Operation, "qualified-native-integration-v1", Intent, Operation, Result,
                              Request_Binding => Claim, Request_Context => Context_Digest);
         if Result.Kind /= Success then return; end if;
         Read_Journal (Store, Journal_Operation, Journal_Item, State, Result);
      end if;
      if Result.Kind /= Success then return; end if;
      if not Has_Exact_Intent (Journal_Item, Intent, Operation) then
         Result := Make_Result
           (Integrity_Error, "qualified journal has another intent", "qm.integration.qualified-intent");
         return;
      end if;
      S.Read_Operation_Binding (Store, Journal_Operation, S.Producer_Request, Bound, Result);
      if Result.Kind /= Success then return; end if;
      S.Read_Operation_Binding (Store, Journal_Operation, S.Caller_Context, Caller, Result);
      if Result.Kind /= Success then return; end if;
      if To_String (Bound) /= Claim or else To_String (Caller) /= Context_Digest then
         Result := Make_Result
           (Integrity_Error, "qualified journal evidence differs", "qm.integration.qualified-binding");
      end if;
   end Load_Journal;

   procedure Decode_Retained is
   begin
      Response := (Status => Make_Result (Success), Document => Retained, others => <>);
      Native.Decode_Qualified_Outcome (Response, Context.Native, Outcome, Result);
   end Decode_Retained;

   procedure Load_Outcome is
   begin
      S.Read_Integration_Outcome (Store, Operation, Retained, Result);
      if Result.Kind = Success then
         Decode_Retained;
         Has_Outcome := Result.Kind = Success;
      elsif Result.Kind = Not_Found and then State in
        Quality_Manager.Journal.Prepared | Quality_Manager.Journal.Invoking
      then
         Result := Make_Result (Success);
      elsif Result.Kind = Not_Found then
         Result := Make_Result
           (Integrity_Error, "qualified journal lacks its native outcome", "qm.integration.outcome-missing");
      end if;
   end Load_Outcome;

   procedure Invoke_Native is
   begin
      Native.Integrate_Qualified (Runner, Context.Native, Response);
   end Invoke_Native;

   procedure Invoke is
   begin
      if Has_Outcome then return; end if;
      if Quality_Manager.Integrations.Processes.Current_Fence /= null then
         --  Existing release fences may synchronously read this same store. Calling one while its handle is
         --  yielded would re-enter the serialized owner and deadlock. No fence is silently disabled or replaced.
         Result := Make_Result
           (Incompatible_Contract, "qualified integration requires an independent cancellation monitor",
            "qm.integration.fence-monitor");
         return;
      end if;
      S.Prepare_Qualified_Integration (Store, Quality_Manager.Integration_Contexts.Encode (Context), Now, Result);
      if Result.Kind /= Success then return; end if;
      if State = Quality_Manager.Journal.Prepared then
         S.Advance_Operation (Store, Journal_Operation, State, Quality_Manager.Journal.Invoking, Operation, "", Result);
         if Result.Kind /= Success then return; end if;
         State := Quality_Manager.Journal.Invoking;
      end if;
      S.With_Independent_Writer (Store, Invoke_Native'Access, Result);
      if Result.Kind /= Success then return; end if;
      Native.Decode_Qualified_Outcome (Response, Context.Native, Outcome, Result);
      if Result.Kind /= Success then return; end if;
      S.Record_Integration_Outcome (Store, Operation, To_String (Response.Document), Result);
      if Result.Kind = Success then
         Retained := Response.Document;
         Has_Outcome := True;
      end if;
   end Invoke;

   procedure Advance_Work is
      Candidate : Quality_Manager.Candidates.Evidence;
      Work : S.Stored_Entity;
      Lease_Generation : constant Interfaces.Unsigned_64 :=
        Interfaces.Unsigned_64'Value (To_String (Context.Native (C.Fence)));
      Target : constant Quality_Manager.Model.Work_State :=
        (if Outcome.Verification = Native.Failed_Verification then Quality_Manager.Model.Needs_Intervention
         else Quality_Manager.Model.Awaiting_Assessment);
   begin
      S.Read_Candidate (Store, To_String (Context.Work_Id), Candidate, Result);
      if Result.Kind /= Success then return; end if;
      S.Read (Store, To_String (Context.Work_Id), Work, Result);
      if Result.Kind /= Success then return; end if;
      if To_String (Work.State) /= Quality_Manager.Model.Awaiting_Integration'Image then
         if To_String (Candidate.Integration_Operation) /= Operation
           or else Candidate.Integrated_Native_Source /= Outcome.Snapshot.Source_Fingerprint
         then
            Result := Make_Result
              (Integrity_Error, "work does not retain this integration", "qm.integration.work-outcome");
         end if;
         return;
      end if;
      Candidate.Integration_Operation := To_Unbounded_String (Operation);
      Candidate.Integrated_Native_Source := Outcome.Snapshot.Source_Fingerprint;
      S.Advance_Candidate
        (Store, Candidate, Quality_Manager.Model.Awaiting_Integration, Target,
         Work.Generation, To_String (Context.Native (C.Lease_Owner)), Lease_Generation, Now,
         (if Outcome.Verification = Native.Failed_Verification
          then "native application retained; failed native verification requires independent intervention"
          else "native qualified application retained; independent registered-source verification remains required"),
         Result);
   end Advance_Work;

   procedure Reconcile is
   begin
      if State = Quality_Manager.Journal.Committed then return; end if;
      if State = Quality_Manager.Journal.Invoking then
         S.Advance_Operation
           (Store, Journal_Operation, State, Quality_Manager.Journal.Reconciling, Operation,
            GNAT.SHA256.Digest (To_String (Retained)), Result);
         if Result.Kind /= Success then return; end if;
         State := Quality_Manager.Journal.Reconciling;
      end if;
      Advance_Work;
      if Result.Kind /= Success then return; end if;
      S.Advance_Operation
        (Store, Journal_Operation, State, Quality_Manager.Journal.Committed, Operation,
         GNAT.SHA256.Digest (To_String (Retained)), Result);
   end Reconcile;
begin
   Outcome := (others => <>);
   Result := C.Validate (Context.Native);
   if Result.Kind /= Success then return; end if;
   if Claim'Length > 16_384 then
      Result := Make_Result (Resource_Limit, "qualified claim exceeds journal bound", "qm.integration.claim-limit");
      return;
   end if;
   Load_Journal;
   if Result.Kind /= Success then return; end if;
   if State in Quality_Manager.Journal.Aborted | Quality_Manager.Journal.Needs_Intervention then
      Result := Make_Result
        (Authorization_Required, "qualified integration requires intervention", "qm.integration.stopped");
      return;
   end if;
   Load_Outcome;
   if Result.Kind /= Success then return; end if;
   Invoke;
   if Result.Kind /= Success then return; end if;
   Reconcile;
   if Result.Kind = Success and then Outcome.Verification = Native.Failed_Verification then
      --  The native application committed even though its verification failed. Historical replay retains both
      --  facts without granting recovery authority or fabricating an independent registered-source verdict.
      Result := Make_Result (Negative_Result, "native post-integration verification failed; intervention required",
                             "qm.integration.verification-failed");
   end if;
end Integrate_Qualified;
