with Jsonlib.Serializers;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Integration_Contexts;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Integrations.JSON_CLI;

separate (Quality_Manager.Storage)
procedure Advance_Candidate
  (Item : in out Store;
   Value : Quality_Manager.Candidates.Evidence;
   Expected_State, New_State : Quality_Manager.Model.Work_State;
   Expected_Generation : Interfaces.Unsigned_64;
   Lease_Owner : String;
   Lease_Generation, Now : Interfaces.Unsigned_64;
   Cause : String;
   Result : out Operation_Result;
   Permit : access constant Correction_Permit := null;
   Restart_Verification : Boolean := False;
   New_Measurement : Boolean := False) is
   use Quality_Manager.Model;
   use Quality_Manager.Identities;
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Work, Candidate, Lease, Existing, Receipt, Mapping_Row : Stored_Entity;
   Typed_Work : Quality_Manager.Storage.Schema.Work_Item;
   Mapping : Quality_Manager.Storage.Schema.Dispatch;
   Previous : Quality_Manager.Candidates.Evidence;
   Status : Database.Status.Result;
   New_Candidate : Boolean := False;
   Retiring : constant Boolean := New_State = Quality_Manager.Model.Queued;
   Checked_Now : Interfaces.Unsigned_64;
   Next_Id : Positive := Item.Next_Id;
   Previous_Payload, Replay_Payload : Unbounded_String;
   Payload : constant String := Quality_Manager.Candidates.Encode (Value);
   function Q (Text : String) return String is ('"' & Jsonlib.Serializers.Escape (Text) & '"');
   Event_Key : constant String := "candidate-event:" & Canonical_Digest
     ([Text_Value ("qm-candidate-event-v1"), Text_Value (To_String (Value.Work_Id)),
       Number_Value (Expected_Generation), Text_Value (Expected_State'Image), Text_Value (New_State'Image)]);
   Audit : constant String :=
     "{""cause"":" & Q (Cause) & ",""lease_owner"":" & Q (Lease_Owner)
     & ",""lease_generation"":" & Q (Ada.Strings.Fixed.Trim (Lease_Generation'Image, Ada.Strings.Both))
     & ",""evidence"":" & Payload & "}";
   Event : Stored_Entity :=
     (Kind => Event_Record, Entity_Key => To_Unbounded_String (Event_Key),
      State => To_Unbounded_String (Expected_State'Image & "->" & New_State'Image),
      Payload => To_Unbounded_String (Blob_Reference (Audit, "candidate-audit-v1")),
      Terminal => True, Generation => 1, others => <>);

   procedure Reject (Kind : Result_Kind; Message, Code : String) is
   begin
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Kind, Message, Code);
   end Reject;

   function Found (Key : String; Row : out Stored_Entity) return Boolean is
   begin
      Find_In_Transaction (Item, Tx, Key, Row, Status);
      if Database.Status.Is_Ok (Status) then return True; end if;
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "read candidate binding");
      return False;
   end Found;

   procedure Check_Replay (Handled : out Boolean) is
   begin
      Handled := True;
      Find_In_Transaction (Item, Tx, Event_Key, Existing, Status);
      if Database.Status.Is_Ok (Status) then
         Read_Blob (Item, Tx, Event_Key & ":audit", To_String (Existing.Payload),
                    "candidate-audit-v1", Replay_Payload, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Read_Blob (Item, Tx, Event_Key & ":evidence", Blob_Reference (Payload, "candidate-evidence-v1"),
                    "candidate-evidence-v1", Previous_Payload, Result);
         Database.Transactions.Rollback (Tx);
         if Result.Kind /= Success then return; end if;
         Result := (if Same (Existing, Event) and then To_String (Replay_Payload) = Audit then Make_Result (Success)
                    else Make_Result (Integrity_Error, "candidate event identity reused", "qm.candidate.replay"));
         return;
      elsif Status.Code /= Database.Status.Not_Found then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read candidate event");
         return;
      end if;
      Handled := False;
      Result := Make_Result (Success);
   end Check_Replay;

   procedure Check_Dispatch is
   begin
      if not Found ("active-dispatch:" & To_String (Typed_Work.Global_Remediation), Mapping_Row) then return; end if;
      Quality_Manager.Storage.Decoding.Decode_Active_Dispatch
        (Mapping_Row, To_String (Typed_Work.Global_Remediation), Mapping, Result);
      if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
      if Mapping.Work_Id /= Typed_Work.Work_Id or else Mapping.Native_Task_Id /= Value.Native.Task_Id
        or else Mapping.Improve_Task.Plan_Id /= Typed_Work.Improve_Plan_Id
        or else Natural (Mapping.Improve_Task.Revision) /= Typed_Work.Improve_Revision
        or else Mapping.Improve_Task.Task_Id /= Typed_Work.Improve_Task_Id
      then
         Reject (Integrity_Error, "candidate dispatch binding changed", "qm.candidate.dispatch");
      end if;
   end Check_Dispatch;

   procedure Check_Work is
   begin
      if not Found (To_String (Value.Work_Id), Work) then return; end if;
      if Work.Kind /= Work_Item_Record or else To_String (Work.State) /= Expected_State'Image
        or else Work.Generation /= Expected_Generation or else Work.Terminal
      then
         Reject (Invalid_Request, "candidate work precondition changed", "qm.candidate.stale");
         return;
      elsif To_String (Value.Work_Digest) /= Quality_Manager.Candidates.Work_Digest (To_String (Work.Payload)) then
         Reject (Integrity_Error, "candidate work binding changed", "qm.candidate.work-binding");
         return;
      end if;
      Quality_Manager.Storage.Decoding.Decode_Work (Work, Typed_Work, Result);
      if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
      if Length (Typed_Work.Planned_Source_Fingerprint) = 0 then
         Reject (Not_Ready, "registered source identity is missing", "qm.candidate.source");
         return;
      end if;
      Check_Dispatch;
   end Check_Work;

   procedure Check_Fence is
      Qualified : Boolean := False;

      procedure Check_Qualified_Outcome is
         package C renames Quality_Manager.Integration_Contracts;
         Context_Row, Outcome_Row : Stored_Entity;
         Context_Text, Outcome_Text : Unbounded_String;
         Context : Quality_Manager.Integration_Contexts.Context;
         Native : Quality_Manager.Integrations.JSON_CLI.Response;
         Outcome : Quality_Manager.Integrations.Runner.Qualified_Outcome;
         use type Quality_Manager.Integrations.Runner.Verification_State;
         Operation : constant String := To_String (Value.Integration_Operation);

         function Headers_Valid return Boolean is
           (Context_Row.Kind = Event_Record and then Context_Row.Terminal and then Context_Row.Generation = 1
            and then To_String (Context_Row.State) = "integration-context-v1"
            and then Outcome_Row.Kind = Event_Record and then Outcome_Row.Terminal and then Outcome_Row.Generation = 1
            and then To_String (Outcome_Row.State) = "qualified-integration-outcome-v1");

         function Subject_Matches return Boolean is
           (Context.Work_Id = Value.Work_Id
            and then C.Matches_Candidate (Context.Native, Value, To_String (Typed_Work.Project.Canonical_Path))
            and then Outcome.Snapshot.Source_Fingerprint = Value.Integrated_Native_Source
            and then (New_State /= Awaiting_Assessment or else
              (Context.Native (C.Lease_Owner) = To_Unbounded_String (Lease_Owner)
               and then Interfaces.Unsigned_64'Value (To_String (Context.Native (C.Fence))) = Lease_Generation)));
      begin
         Find_In_Transaction (Item, Tx, "integration-outcome:" & Operation, Outcome_Row, Status);
         if Status.Code = Database.Status.Not_Found then return;
         elsif not Database.Status.Is_Ok (Status) then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read qualified application fence");
            return;
         end if;
         if not Found ("integration-context:" & Operation, Context_Row) then return; end if;
         if not Headers_Valid then
            Reject (Integrity_Error, "qualified application headers disagree", "qm.candidate.application");
            return;
         end if;
         Read_Blob (Item, Tx, "integration-context:" & Operation & ":payload", To_String (Context_Row.Payload),
                    "integration-context-v1", Context_Text, Result, Quality_Manager.Integration_Contexts.Maximum_Bytes);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Quality_Manager.Integration_Contexts.Decode
           (To_String (Context_Text), Context, Result, Historical => True);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Read_Blob (Item, Tx, "integration-outcome:" & Operation & ":payload", To_String (Outcome_Row.Payload),
                    "qualified-integration-outcome-v1", Outcome_Text, Result, 65_536);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Native := (Status => Make_Result (Success), Document => Outcome_Text, others => <>);
         Quality_Manager.Integrations.Runner.Decode_Qualified_Outcome (Native, Context.Native, Outcome, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if Outcome.Verification = Quality_Manager.Integrations.Runner.Failed_Verification then
            Reject (Negative_Result, "failed native verification requires recovery", "qm.candidate.application-failed");
            return;
         end if;
         if not Subject_Matches then
            Reject (Integrity_Error, "qualified application provenance differs", "qm.candidate.application-binding");
            return;
         end if;
         Qualified := New_State = Awaiting_Assessment;
      end Check_Qualified_Outcome;
   begin
      if New_State in Awaiting_Assessment | Verifying | Verified | Integration_Recovery then
         Check_Qualified_Outcome;
         if Result.Kind /= Success then return; end if;
      end if;
      declare
         Resource : constant String :=
           (if not Qualified and then New_State in Awaiting_Assessment | Verifying | Verified | Integration_Recovery
            then "project-integration:" else "project-execution:") & Canonical_Digest
              ([Text_Value (To_String (Typed_Work.Project.Quality_Database_Id)),
                Number_Value (Interfaces.Unsigned_64 (Typed_Work.Project.Quality_Project_Id)),
                Text_Value (To_String (Typed_Work.Project.Canonical_Path))]);
      begin
         if not Found ("lease:" & Resource, Lease) then return; end if;
      end;
      Checked_Now := Interfaces.Unsigned_64'Max
        (Now, Interfaces.Unsigned_64 (Long_Long_Integer'Max
          (0, Long_Long_Integer (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)))));
      if Restart_Verification then
         --  A caller-supplied future time cannot expire a live lease. Compare
         --  and replace the old epoch inside the candidate event transaction.
         declare
            Actual : constant Interfaces.Unsigned_64 :=
              Interfaces.Unsigned_64 (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
         begin
            if Lease.Kind /= Lease_Record or else To_String (Lease.State) /= Lease_Owner
              or else Lease.Generation = 0 or else Lease.Generation + 1 /= Lease_Generation
              or else Lease_Generation > Interfaces.Unsigned_64 (Interfaces.Integer_64'Last)
              or else Interfaces.Unsigned_64'Value (To_String (Lease.Payload)) not in 1 .. Actual
              or else Now > Actual
            then
               Reject (Authorization_Required, "verification lease is not reclaimable", "qm.candidate.reclaim");
               return;
            end if;
            Lease.Generation := Lease_Generation;
            Lease.Payload := To_Unbounded_String (Interfaces.Unsigned_64'Image (Actual + 1_800));
         end;
      end if;
      if Lease.Kind /= Lease_Record or else To_String (Lease.State) /= Lease_Owner
        or else Lease.Generation /= Lease_Generation
        or else Interfaces.Unsigned_64'Value (To_String (Lease.Payload)) <= Checked_Now
      then
         Reject (Authorization_Required, "candidate coordinator lease was lost", "qm.candidate.fenced");
         return;
      end if;
   end Check_Fence;

   function Unexported (Evidence : Quality_Manager.Candidates.Evidence) return Boolean is
     (Length (Evidence.Candidate_Id) = 0 and then Length (Evidence.Manifest_Digest) = 0
      and then Length (Evidence.Request_Digest) = 0 and then Length (Evidence.Candidate_Source) = 0
      and then Evidence.Assessment_Run = 0 and then Length (Evidence.Preliminary_Report) = 0
      and then not Evidence.Target_Satisfied and then Length (Evidence.Qualification_Digest) = 0
      and then Length (Evidence.Integration_Operation) = 0 and then Length (Evidence.Integrated_Native_Source) = 0
      and then Length (Evidence.Final_Verification) = 0);

   procedure Check_Retirement is
   begin
      if not Retiring then return; end if;
      if Expected_State /= Blocked
        or else (not Unexported (Previous) and then
                 (Permit = null or else not Permit.Authorized or else Length (Value.Candidate_Id) = 0
                  or else Length (Value.Qualification_Digest) > 0 or else Length (Value.Integration_Operation) > 0
                  or else Length (Value.Integrated_Native_Source) > 0 or else Length (Value.Final_Verification) > 0))
        or else Quality_Manager.Candidates.Encode (Previous) /= Payload
      then
         Reject (Not_Ready, "retirement requires an exact eligible blocked observation",
                 "qm.candidate.retry-subject");
         return;
      end if;
      Find_In_Transaction
        (Item, Tx, "retired-candidate:" & To_String (Value.Work_Id) & ":"
         & Quality_Manager.Candidates.Subject_Digest (Value), Existing, Status);
      if Database.Status.Is_Ok (Status) then
         Reject (Integrity_Error, "native observation was already retired", "qm.candidate.retry-reused");
      elsif Status.Code /= Database.Status.Not_Found then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "check retired native observation");
      end if;
   end Check_Retirement;

   procedure Load_Previous is
   begin
      Find_In_Transaction (Item, Tx, "candidate:" & To_String (Value.Work_Id), Candidate, Status);
      if Status.Code = Database.Status.Not_Found then
         if New_State /= Awaiting_Candidate or else Expected_State /= Executing then
            Reject (Not_Ready, "initial native candidate observation is missing", "qm.candidate.missing");
            return;
         end if;
         New_Candidate := True;
         Candidate := (Internal_Id => Item.Next_Id, Kind => Candidate_Record,
                       Entity_Key => To_Unbounded_String ("candidate:" & To_String (Value.Work_Id)), others => <>);
      elsif not Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read previous candidate");
         return;
      else
         if Candidate.Kind /= Candidate_Record or else Candidate.State /= Work.State
           or else Candidate.Generation /= Work.Generation
         then
            Reject (Integrity_Error, "candidate progress differs from work", "qm.candidate.progress");
            return;
         end if;
         declare
            Pointer : constant String := To_String (Candidate.Payload);
            Cut : constant Natural := Ada.Strings.Fixed.Index (Pointer, String'(1 => ASCII.LF));
         begin
            if Cut = 0 then
               Reject (Integrity_Error, "candidate evidence pointer is missing", "qm.candidate.pointer");
               return;
            end if;
            Read_Blob (Item, Tx, Pointer (Pointer'First .. Cut - 1) & ":evidence",
                       Pointer (Cut + 1 .. Pointer'Last), "candidate-evidence-v1", Previous_Payload, Result);
         end;
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Quality_Manager.Candidates.Decode (To_String (Previous_Payload), Previous, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if New_Measurement then
            --  The old event and AQ request remain immutable. Only the two
            --  assessment references may differ in the successor event.
            declare
               Expected : Quality_Manager.Candidates.Evidence := Previous;
            begin
               Expected.Assessment_Run := Value.Assessment_Run;
               Expected.Request_Digest := Value.Request_Digest;
               if (Previous.Assessment_Run = 0) /= (Expected_State = Candidate_Assessing)
                 or else Value.Assessment_Run <= Previous.Assessment_Run
                 or else Previous.Request_Digest = Value.Request_Digest
                 or else Length (Previous.Preliminary_Report) > 0 or else Length (Previous.Qualification_Digest) > 0
                 or else Quality_Manager.Candidates.Encode (Expected) /= Payload
               then
                  Reject (Integrity_Error, "new measurement changed subject", "qm.candidate.remeasurement");
               end if;
               return;
            end;
         end if;
         if (Restart_Verification and then Previous_Payload /= Payload)
           or else not Quality_Manager.Candidates.Preserves (Previous, Value)
         then
            Reject (Integrity_Error, "established candidate evidence changed", "qm.candidate.substitution");
            return;
         end if;
         Check_Retirement;
      end if;
   end Load_Previous;

   procedure Check_Qualification is
      package Q renames Quality_Manager.Qualification;
      Complete : Unbounded_String;
      Parsed : Q.Request;
      Verdict : Q.Decision;
   begin
      if New_State in Candidate_Qualified | Awaiting_Integration | Awaiting_Assessment | Verifying | Verified
        | Integration_Recovery
      then
         if not Found ("candidate-qualification:" & To_String (Value.Qualification_Digest), Receipt) then
            return;
         end if;
         if Receipt.Kind /= Verification_Record or else not Receipt.Terminal
           or else To_String (Receipt.State) /= "candidate-qualified-v1"
           or else To_String (Receipt.Payload) /= Quality_Manager.Candidates.Qualification_Binding (Value)
         then
            Reject (Not_Ready, "independent qualification receipt does not match", "qm.candidate.receipt");
            return;
         end if;
         Read_Qualification_In_Transaction
           (Item, Tx, To_String (Value.Qualification_Digest),
            Quality_Manager.Candidates.Qualification_Binding (Value), Complete, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if New_State in Candidate_Qualified | Awaiting_Integration then
            Q.Decode (To_String (Complete), Parsed, Result);
            if Result.Kind = Success then Q.Evaluate (Parsed, Checked_Now, Verdict, Result); end if;
            if Result.Kind = Success then
               Check_Impact (Item, Tx, Typed_Work.Project, Parsed.Gates (Q.Impact), Result);
            end if;
            if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         end if;
      end if;
   end Check_Qualification;

   procedure Commit_Progress is
   begin
      Work.State := To_Unbounded_String (New_State'Image);
      Work.Terminal := Quality_Manager.Transitions.Is_Terminal (New_State);
      Work.Generation := Work.Generation + 1;
      if Retiring then
         --  Keep the exact old evidence and its event pointer; only remove its active alias.
         --  The attempt journal is untouched and the execution adapter owns the budget guard.
         Candidate.Entity_Key := To_Unbounded_String
           ("retired-candidate:" & To_String (Value.Work_Id) & ":"
            & Quality_Manager.Candidates.Subject_Digest (Value));
         Candidate.Terminal := True;
      else
         Candidate.State := Work.State;
         Candidate.Terminal := Work.Terminal;
         Candidate.Generation := Work.Generation;
         Candidate.Payload := To_Unbounded_String
           (Event_Key & ASCII.LF & Blob_Reference (Payload, "candidate-evidence-v1"));
      end if;
      Event.Internal_Id := Item.Next_Id + Boolean'Pos (New_Candidate);
      Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Work);
      if Database.Status.Is_Ok (Status) then
         Status := (if New_Candidate then Entity_Tables.Insert (Tx, Item.DB, Item.Table, Candidate)
                    else Entity_Tables.Update (Tx, Item.DB, Item.Table, Candidate));
      end if;
      if Database.Status.Is_Ok (Status) and then Restart_Verification then
         Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Lease);
      end if;
      if Database.Status.Is_Ok (Status) and then Retiring and then Permit /= null and then Permit.Authorized then
         --  A new supervised job has its own owner. Release only this exact live fence in the same commit.
         Lease.Payload := To_Unbounded_String (Interfaces.Unsigned_64'Image (0));
         Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Lease);
      end if;
      if Database.Status.Is_Ok (Status) then Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Event); end if;
      Next_Id := Event.Internal_Id + 1;
      Store_Blob (Item, Tx, Event_Key & ":evidence", Payload, Next_Id, Status);
      Store_Blob (Item, Tx, Event_Key & ":audit", Audit, Next_Id, Status);
      if Database.Status.Is_Ok (Status) then
         Status := Database.Transactions.Commit (Tx);
      else
         Database.Transactions.Rollback (Tx);
      end if;
      if Database.Status.Is_Ok (Status) then
         Item.Next_Id := Next_Id;
         Result := Make_Result (Success);
      else
         Result := Database_Failure (Status, "commit candidate evidence and progress");
      end if;
   end Commit_Progress;
   Replayed : Boolean;
begin
   if (Ada.Strings.Fixed.Index (Cause, "repair-v1:") = 1
       or else Ada.Strings.Fixed.Index (Cause, "repair-exhausted:") = 1) and then
     (Permit = null or else not Permit.Authorized)
   then
      Result := Make_Result (Authorization_Required, "repair requires independent rejection", "qm.candidate.repair");
      return;
   end if;
   if Restart_Verification and then Expected_State = Needs_Intervention and then New_State = Blocked
     and then Permit /= null and then Permit.Authorized and then not New_Measurement
   then
      Result := Quality_Manager.Transitions.Validate (Expected_State, New_State);
      if Result.Kind /= Success then return; end if;
   elsif Restart_Verification or else New_Measurement then
      --  An expired assessment can reclaim only the identical pending evidence.
      --  A replacement request may be recorded only with its completed run.
      if Permit /= null or else (Restart_Verification and then New_Measurement)
        or else not
          ((Expected_State = Candidate_Verifying and then New_State = Candidate_Verifying)
           or else (Expected_State = Candidate_Assessing and then
             ((Restart_Verification and then New_State = Candidate_Assessing)
              or else (New_Measurement and then New_State = Candidate_Verifying))))
      then
         Result := Make_Result (Invalid_Request, "only pending candidate checks may restart", "qm.candidate.phase");
         return;
      end if;
   else
      Result := Quality_Manager.Transitions.Validate (Expected_State, New_State);
      if Result.Kind /= Success then return; end if;
   end if;
   Result := Quality_Manager.Candidates.Validate (Value, New_State);
   if Result.Kind /= Success then return; end if;
   if Lease_Owner = "" or else Lease_Generation = 0 or else Cause'Length not in 1 .. 1_024
     or else Payload'Length > 16_384 or else Audit'Length > 16_384
   then
      Result := Make_Result (Invalid_Request, "candidate coordination is incomplete", "qm.candidate.coordination");
      return;
   end if;
   Begin_Write (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Check_Replay (Replayed);
   if Replayed then return; end if;
   Check_Work;
   if Result.Kind /= Success then return; end if;
   Check_Fence;
   if Result.Kind /= Success then return; end if;
   Load_Previous;
   if Result.Kind /= Success then return; end if;
   Check_Qualification;
   if Result.Kind /= Success then return; end if;
   Commit_Progress;
exception
   when Constraint_Error =>
      Reject (Integrity_Error, "candidate generation or lease is malformed", "qm.candidate.range");
end Advance_Candidate;
