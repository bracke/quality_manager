with GNAT.SHA256;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Recovery_Contracts;

separate (Quality_Manager.Dispatch)
procedure Recover_Qualified
  (Store : in out Quality_Manager.Storage.Store; Runner : Quality_Manager.Integrations.Runner.Adapter;
   Context : Quality_Manager.Recovery_Contexts.Context; Now : Interfaces.Unsigned_64;
   Outcome : out Quality_Manager.Integrations.Runner.Recovery_Outcome; Result : out Operation_Result) is
   package C renames Quality_Manager.Recovery_Contracts;
   package Native renames Quality_Manager.Integrations.Runner;
   package S renames Quality_Manager.Storage;
   use Quality_Manager.Identities;
   use type Native.Restoration_State;
   use type Quality_Manager.Integrations.Processes.Cancellation_Check;
   Operation : constant String := To_String (Context.Native (C.Recovery_Operation));
   Journal_Operation : constant Operation_Id := Operation_Identity ("qualified-native-recovery-v1", Operation);
   Claim, Context_Digest, Intent : Unbounded_String;
   Journal_Item : S.Stored_Entity;
   State : Quality_Manager.Journal.Journal_State := Quality_Manager.Journal.Prepared;
   Response : Quality_Manager.Integrations.JSON_CLI.Response;
   Retained, Bound, Caller, Authorization, Authorization_Id, Original_Payload : Unbounded_String;
   Original : Quality_Manager.Integration_Contexts.Context;
   Has_Outcome : Boolean := False;

   procedure Load_Journal is
   begin
      Read_Journal (Store, Journal_Operation, Journal_Item, State, Result);
      if Result.Kind = Not_Found then
         S.Prepare_Qualified_Recovery (Store, Quality_Manager.Recovery_Contexts.Encode (Context), Now, Result);
         if Result.Kind /= Success then return; end if;
         S.Prepare_Operation
           (Store, Journal_Operation, "qualified-native-recovery-v1", To_String (Intent), Operation, Result,
            Request_Binding => To_String (Claim), Request_Context => To_String (Context_Digest));
         if Result.Kind /= Success then return; end if;
         Read_Journal (Store, Journal_Operation, Journal_Item, State, Result);
      end if;
      if Result.Kind /= Success then return; end if;
      if not Has_Exact_Intent (Journal_Item, To_String (Intent), Operation) then
         Result := Make_Result (Integrity_Error, "recovery journal has another intent", "qm.recovery.journal-intent");
         return;
      end if;
      S.Read_Operation_Binding (Store, Journal_Operation, S.Producer_Request, Bound, Result);
      if Result.Kind /= Success then return; end if;
      S.Read_Operation_Binding (Store, Journal_Operation, S.Caller_Context, Caller, Result);
      if Result.Kind /= Success then return; end if;
      if Bound /= Claim or else Caller /= Context_Digest then
         Result := Make_Result (Integrity_Error, "recovery journal evidence differs", "qm.recovery.journal-binding");
      end if;
   end Load_Journal;

   procedure Decode is
   begin
      if Response.Status.Kind not in Success | Negative_Result then Result := Response.Status; return; end if;
      S.Read_Recovery_Authorization (Store, Operation, Authorization, Authorization_Id, Result);
      if Result.Kind /= Success then return; end if;
      S.Read_Integration_Context
        (Store, To_String (Context.Native (C.Integration_Operation)), Original_Payload, Result);
      if Result.Kind /= Success then return; end if;
      Quality_Manager.Integration_Contexts.Decode
        (To_String (Original_Payload), Original, Result, Historical => True);
      if Result.Kind /= Success then return; end if;
      Native.Decode_Recovery_Outcome (Response, Context.Native, Original.Native, To_String (Authorization_Id),
                                      Outcome, Result);
   end Decode;

   procedure Load_Outcome is
      Code : Integer;
   begin
      S.Read_Recovery_Outcome (Store, Operation, Retained, Code, Result);
      if Result.Kind = Success then
         Response :=
           (Status => Make_Result (if Code = 0 then Success else Negative_Result), Exit_Status => Code,
            Document => Retained, others => <>);
         Decode;
         Has_Outcome := Result.Kind = Success;
      elsif Result.Kind = Not_Found and then State in
        Quality_Manager.Journal.Prepared | Quality_Manager.Journal.Invoking
      then
         Result := Make_Result (Success);
      elsif Result.Kind = Not_Found then
         Result := Make_Result
           (Integrity_Error, "recovery journal lacks its native outcome", "qm.recovery.outcome-missing");
      end if;
   end Load_Outcome;

   procedure Invoke_Native is
   begin
      Native.Recover_Qualified (Runner, Context.Native, Response);
   end Invoke_Native;

   procedure Invoke is
   begin
      if Has_Outcome then return; end if;
      if Quality_Manager.Integrations.Processes.Current_Fence /= null then
         Result := Make_Result
           (Incompatible_Contract, "qualified recovery requires an independent cancellation monitor",
            "qm.recovery.cancellation-monitor");
         return;
      end if;
      if State = Quality_Manager.Journal.Prepared then
         S.Advance_Operation
           (Store, Journal_Operation, State, Quality_Manager.Journal.Invoking, Operation, "", Result);
         if Result.Kind /= Success then return; end if;
         State := Quality_Manager.Journal.Invoking;
      end if;
      S.With_Independent_Writer (Store, Invoke_Native'Access, Result);
      if Result.Kind /= Success then return; end if;
      Decode;
      if Result.Kind /= Success then return; end if;
      S.Record_Recovery_Outcome (Store, Operation, To_String (Response.Document), Response.Exit_Status, Result);
      if Result.Kind = Success then
         Retained := Response.Document;
         Has_Outcome := True;
      end if;
   end Invoke;

   procedure Reconcile is
      Target : constant Quality_Manager.Journal.Journal_State :=
        (case Outcome.State is
            when Native.Restored => Quality_Manager.Journal.Committed,
            when Native.Aborted => Quality_Manager.Journal.Aborted,
            when others => Quality_Manager.Journal.Needs_Intervention);
   begin
      if Quality_Manager.Journal.Is_Terminal (State) then
         if State /= Target then
            Result := Make_Result
              (Integrity_Error, "recovery journal contradicts its native result", "qm.recovery.terminal");
         end if;
      else
         if State = Quality_Manager.Journal.Invoking then
            S.Advance_Operation
              (Store, Journal_Operation, State, Quality_Manager.Journal.Reconciling, Operation,
               GNAT.SHA256.Digest (To_String (Retained)), Result);
            if Result.Kind /= Success then return; end if;
            State := Quality_Manager.Journal.Reconciling;
         end if;
         S.Advance_Operation
           (Store, Journal_Operation, State, Target, Operation, GNAT.SHA256.Digest (To_String (Retained)), Result);
      end if;
      if Result.Kind = Success and then Outcome.State /= Native.Restored then
         Result := Make_Result (Negative_Result, "native recovery ended without restoration", "qm.recovery.negative");
      end if;
   end Reconcile;
begin
   Outcome := (others => <>);
   Result := C.Validate (Context.Native);
   if Result.Kind /= Success then return; end if;
   Claim := To_Unbounded_String (C.Encode_Claim (Context.Native));
   Context_Digest := To_Unbounded_String (GNAT.SHA256.Digest (Quality_Manager.Recovery_Contexts.Encode (Context)));
   Intent := To_Unbounded_String (Canonical_Digest
     ([Text_Value ("qm-qualified-native-recovery-v1"), Text_Value (C.Request_Digest (Context.Native)),
       Text_Value (To_String (Context.Work_Id)), Text_Value (To_String (Context_Digest))]));
   if Length (Claim) > 16_384 then
      Result := Make_Result (Resource_Limit, "recovery claim exceeds journal bound", "qm.recovery.claim-limit");
      return;
   end if;
   Load_Journal;
   if Result.Kind /= Success then return; end if;
   Load_Outcome;
   if Result.Kind /= Success then return; end if;
   Invoke;
   if Result.Kind /= Success then Outcome := (others => <>); return; end if;
   Reconcile;
   if Result.Kind not in Success | Negative_Result then Outcome := (others => <>); end if;
exception
   when Constraint_Error =>
      Outcome := (others => <>);
      Result := Make_Result (Integrity_Error, "complete recovery dispatch evidence is invalid", "qm.recovery.dispatch");
end Recover_Qualified;
