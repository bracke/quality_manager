with GNAT.SHA256;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Integration_Contexts;
with Quality_Manager.Integrations.JSON_CLI;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Policies;
with Quality_Manager.Protection;
with Quality_Manager.Recovery_Contracts;
with Quality_Manager.Recovery_Contexts;

separate (Quality_Manager.Storage)
procedure Process_Qualified_Recovery
  (Item : in out Store; Context : String; Now : Interfaces.Unsigned_64; Authorize : Boolean;
   Reply : out Unbounded_String; Result : out Operation_Result) is
   package C renames Quality_Manager.Recovery_Contracts;
   package Original_Contracts renames Quality_Manager.Integration_Contracts;
   package Contexts renames Quality_Manager.Recovery_Contexts;
   package P renames Quality_Manager.Policies;
   package Protection renames Quality_Manager.Protection;
   use Quality_Manager.Identities;
   use type P.Permission;
   Value : Contexts.Context;
   Original : Quality_Manager.Integration_Contexts.Context;
   Candidate : Quality_Manager.Candidates.Evidence;
   Failure : Quality_Manager.Storage.Schema.Verification;
   Work_Snapshot, Candidate_Snapshot, Failure_Snapshot : Stored_Entity;
   Original_Payload, Native_Payload, Canonical : Unbounded_String;
   Native_Outcome : Quality_Manager.Integrations.Runner.Qualified_Outcome;

   function Clock return Interfaces.Unsigned_64 is
     (Interfaces.Unsigned_64'Max
        (Now, Interfaces.Unsigned_64 (Long_Long_Integer'Max
          (0, Long_Long_Integer (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock))))));

   procedure Persist is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx : Database.Transactions.Transaction;
      Status : Database.Status.Result;
      Work, Current, Verification, Lease, Grant, Rejection, Retained, Prior, Fence_Row, Work_Index : Stored_Entity;
      Typed_Work : Quality_Manager.Storage.Schema.Work_Item;
      Effective : P.Policy_Set;
      Previous, Decision_JSON : Unbounded_String;
      Checked_Now, Deadline, Grant_Deadline : Interfaces.Unsigned_64;
      Next_Id : Positive := Item.Next_Id;
      Operation : constant String := To_String (Value.Native (C.Recovery_Operation));
      Context_Key : constant String := "recovery-context:" & Operation;
      Decision_Key : constant String := "recovery-authorization:" & Operation;
      Work_Key : constant String := "recovery-work:" & Canonical_Digest
        ([Text_Value (To_String (Value.Work_Id)), Text_Value (To_String (Value.Native (C.Integration_Operation))),
          Text_Value (To_String (Value.Native (C.Failure_Id)))]);
      Fence_Key : constant String := "recovery-fence:" & Canonical_Digest
        ([Text_Value (To_String (Value.Native (C.Lease_Resource))),
          Text_Value (To_String (Value.Native (C.Lease_Owner))), Text_Value (To_String (Value.Native (C.Fence)))]);
      Context_Found : Boolean := False;

      procedure Refuse (Kind : Result_Kind; Message, Code : String) is
      begin
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Kind, Message, Code);
      end Refuse;

      function Found (Key : String; Row : out Stored_Entity) return Boolean is
      begin
         Find_In_Transaction (Item, Tx, Key, Row, Status);
         if Database.Status.Is_Ok (Status) then return True; end if;
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read qualified recovery precondition");
         return False;
      end Found;

      function Same_Subject return Boolean is
        (Same (Work, Work_Snapshot) and then Same (Current, Candidate_Snapshot)
         and then Same (Verification, Failure_Snapshot) and then Work.Kind = Work_Item_Record
         and then not Work.Terminal and then To_String (Work.State) = "INTEGRATION_RECOVERY");

      function Original_Matches return Boolean is
        (Original.Work_Id = Value.Work_Id and then C.Matches_Integration (Value.Native, Original.Native)
         and then Original_Contracts.Matches_Candidate
           (Original.Native, Candidate, To_String (Typed_Work.Project.Canonical_Path))
         and then Candidate.Integration_Operation = Value.Native (C.Integration_Operation)
         and then Candidate.Integrated_Native_Source = Value.Native (C.Integrated_Source)
         and then Native_Outcome.Snapshot.Source_Fingerprint = Value.Native (C.Integrated_Source)
         and then To_String (Value.Native (C.Integration_Outcome_SHA256)) =
           Original_Contracts.Outcome_Digest (To_String (Native_Payload)));

      function Failure_Matches return Boolean is
        (Candidate.Final_Verification = Verification.Entity_Key
         and then To_String (Value.Native (C.Failure_SHA256)) = GNAT.SHA256.Digest (To_String (Verification.Payload)));

      procedure Check_Subject is
      begin
         if not Found (To_String (Value.Work_Id), Work)
           or else not Found ("candidate:" & To_String (Value.Work_Id), Current)
           or else not Found (To_String (Value.Native (C.Failure_Id)), Verification)
         then return; end if;
         if not Same_Subject then
            Refuse (Stale_Evidence, "recovery subject or failed verification changed", "qm.recovery.current");
            return;
         end if;
         Quality_Manager.Storage.Decoding.Decode_Work (Work, Typed_Work, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if not Original_Matches or else not Failure_Matches then
            Refuse (Integrity_Error, "recovery substitutes original integration or failure evidence",
                    "qm.recovery.provenance");
         end if;
      end Check_Subject;

      procedure Check_Failure is
         Regressions : constant Natural := Natural'Value (To_String (Failure.Regression_Result));
      begin
         if Failure.Work_Id /= Value.Work_Id
           or else not Equal (Failure.Assessment.Project, Typed_Work.Project)
           or else Failure.Assessment.Run_Id = Typed_Work.Baseline_Assessment_Run
           or else Failure.Candidate_Revision /= Candidate.Integrated_Native_Source
           or else Failure.Source_Fingerprint /= Candidate.Candidate_Source
           or else Failure.Policy_Fingerprint /= Typed_Work.Effective_Policy_Digest
           or else To_String (Failure.Native_Result) /= "COMPLETED_STATE"
           or else Natural'Image (Regressions) /= To_String (Failure.Regression_Result)
         then
            Refuse
              (Stale_Evidence, "verification does not describe this applied candidate", "qm.recovery.failure-source");
         elsif Regressions = 0 and then To_String (Failure.Improve_Result) = "verified" then
            --  Legacy rows omit comparability and freshness verdicts. Ambiguity never authorizes source writes.
            Refuse (Authorization_Required, "retained verification lacks an explicit negative result",
                    "qm.recovery.failure-negative");
         elsif To_String (Failure.Improve_Result) not in "verified" | "unresolved" | "regressed" | "failed" then
            Refuse (Incompatible_Contract, "unknown independent task verification result", "qm.recovery.failure-state");
         end if;
      end Check_Failure;

      procedure Check_Authority is
         Resource : constant String := "project-recovery:" & Canonical_Digest
           ([Text_Value (To_String (Typed_Work.Project.Quality_Database_Id)),
             Number_Value (Interfaces.Unsigned_64 (Typed_Work.Project.Quality_Project_Id)),
             Text_Value (To_String (Typed_Work.Project.Canonical_Path))]);
         Expires : Interfaces.Unsigned_64;
      begin
         Effective := Protection.Effective_Policy (Value.Global_Policy, Value.Project_Policy);
         if (if Length (Typed_Work.Protection_Policy_Digest) > 0 then Typed_Work.Protection_Policy_Digest
             else Typed_Work.Effective_Policy_Digest) /= Effective.Digest
           or else To_String (Value.Native (C.Coordinator_Policy)) /= Quality_Manager.Qualification.Policy_Binding
             (To_String (Typed_Work.Effective_Policy_Digest), To_String (Typed_Work.Protection_Policy_Digest))
           or else Effective.Permissions (P.Integrate_Conflict_Free_Changes) = P.Denied
         then
            Refuse (Authorization_Required, "current recovery policy is changed or denied", "qm.recovery.policy");
            return;
         elsif To_String (Value.Native (C.Lease_Resource)) /= Resource then
            Refuse (Authorization_Required, "recovery names another project resource", "qm.recovery.resource");
            return;
         end if;
         if not Found ("lease:" & Resource, Lease) then return; end if;
         Expires := Interfaces.Unsigned_64'Value (To_String (Lease.Payload));
         if Lease.Kind /= Lease_Record or else Lease.State /= Value.Native (C.Lease_Owner)
           or else Lease.Generation /= Interfaces.Unsigned_64'Value (To_String (Value.Native (C.Fence)))
           or else Expires <= Checked_Now
         then
            Refuse (Authorization_Required, "recovery lease is stale", "qm.recovery.lease");
            return;
         end if;
         Deadline := Interfaces.Unsigned_64'Min (Checked_Now + 300, Expires);
         if not Found ("approval:" & To_String (Value.Recovery_Approval), Grant) then return; end if;
         Find_In_Transaction (Item, Tx, "approval-rejection:" & To_String (Value.Recovery_Approval), Rejection, Status);
         if Database.Status.Is_Ok (Status) then
            Refuse (Authorization_Required, "separate recovery approval was revoked", "qm.recovery.revoked");
            return;
         elsif Status.Code /= Database.Status.Not_Found then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read recovery revocation");
            return;
         end if;
         Protection.Validate_Grant
           (Grant, Typed_Work, "qualified-recovery-v1", C.Request_Digest (Value.Native), To_String (Effective.Digest),
            Checked_Now, Grant_Deadline, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Deadline := Interfaces.Unsigned_64'Min (Deadline, Grant_Deadline);
      end Check_Authority;

      procedure Check_Context is
      begin
         Find_In_Transaction (Item, Tx, Context_Key, Retained, Status);
         if Database.Status.Is_Ok (Status) then
            Context_Found := True;
            if Retained.Kind /= Event_Record or else not Retained.Terminal or else Retained.Generation /= 1
              or else To_String (Retained.State) /= "recovery-context-v1"
            then
               Refuse (Integrity_Error, "recovery context headers disagree", "qm.recovery.context-header");
               return;
            end if;
            Read_Blob (Item, Tx, Context_Key & ":payload", To_String (Retained.Payload), "recovery-context-v1",
                       Previous, Result, Contexts.Maximum_Bytes);
            if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
            if Previous /= Canonical then
               Refuse (Integrity_Error, "recovery operation reused for another context", "qm.recovery.context-replay");
            end if;
         elsif Status.Code /= Database.Status.Not_Found then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read recovery context replay");
         elsif Authorize then
            Refuse (Authorization_Required, "recovery has no independently prepared context", "qm.recovery.intent");
         end if;
      end Check_Context;

      procedure Check_Index (Key, Domain : String; Row : out Stored_Entity) is
      begin
         Find_In_Transaction (Item, Tx, Key, Row, Status);
         if Database.Status.Is_Ok (Status) then
            if Row.Kind /= Event_Record or else not Row.Terminal or else Row.Generation /= 1
              or else To_String (Row.State) /= Domain or else To_String (Row.Payload) /= Operation
            then
               Refuse (Authorization_Required, "recovery resource already belongs to another operation",
                       "qm.recovery.index-use");
            end if;
         elsif Status.Code /= Database.Status.Not_Found then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read exact recovery resource use");
         elsif Context_Found then
            Refuse (Integrity_Error, "prepared recovery resource history is missing", "qm.recovery.index-history");
         end if;
      end Check_Index;

      function Decision_Identity (Issued, Expires : Interfaces.Unsigned_64) return String is
        (Canonical_Digest
           ([Text_Value ("qm-qualified-recovery-authorization-v1"), Text_Value (C.Request_Digest (Value.Native)),
             Number_Value (Issued), Number_Value (Expires)]));

      procedure Check_Decision is
         Issued, Expires : Interfaces.Unsigned_64;
      begin
         Find_In_Transaction (Item, Tx, Decision_Key, Prior, Status);
         if Status.Code = Database.Status.Not_Found then
            Decision_JSON := To_Unbounded_String
              (C.Encode_Authorization (Value.Native, Checked_Now, Deadline, Decision_Identity (Checked_Now, Deadline)));
            return;
         elsif not Database.Status.Is_Ok (Status) then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read recovery decision replay");
            return;
         end if;
         Issued := Interfaces.Unsigned_64'Value (To_String (Prior.State));
         Expires := Prior.Generation;
         if Prior.Kind /= Event_Record or else not Prior.Terminal or else Issued = 0 or else Issued > Checked_Now
           or else Expires <= Checked_Now or else Expires > Deadline
           or else Ada.Strings.Fixed.Trim (Issued'Image, Ada.Strings.Both) /= To_String (Prior.State)
         then
            Refuse (Stale_Evidence, "original recovery decision is expired or invalid", "qm.recovery.decision-time");
            return;
         end if;
         Read_Blob (Item, Tx, Decision_Key & ":payload", To_String (Prior.Payload),
                    "qualified-recovery-authorization-v1", Decision_JSON, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if To_String (Decision_JSON) /=
           C.Encode_Authorization (Value.Native, Issued, Expires, Decision_Identity (Issued, Expires))
         then
            Refuse (Integrity_Error, "immutable recovery decision differs", "qm.recovery.decision-replay");
         end if;
      end Check_Decision;

      procedure Insert_Row (Row : in out Stored_Entity) is
      begin
         if not Database.Status.Is_Ok (Status) then return; end if;
         Row.Internal_Id := Next_Id;
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Row);
         Next_Id := Next_Id + 1;
      end Insert_Row;

      procedure Commit is
      begin
         if Deadline <= Clock or else (Authorize and then Length (Prior.Entity_Key) > 0
                                      and then Prior.Generation <= Clock)
         then
            Refuse (Stale_Evidence, "recovery authority expired before durable admission", "qm.recovery.commit-time");
            return;
         end if;
         Status := Database.Status.Success;
         if not Context_Found then
            Retained :=
              (Kind => Event_Record, Entity_Key => To_Unbounded_String (Context_Key),
               State => To_Unbounded_String ("recovery-context-v1"),
               Payload => To_Unbounded_String (Blob_Reference (To_String (Canonical), "recovery-context-v1")),
               Terminal => True, Generation => 1, others => <>);
            Insert_Row (Retained);
            Store_Blob (Item, Tx, Context_Key & ":payload", To_String (Canonical), Next_Id, Status);
            Fence_Row :=
              (Kind => Event_Record, Entity_Key => To_Unbounded_String (Fence_Key),
               State => To_Unbounded_String ("qualified-recovery-fence-v1"),
               Payload => To_Unbounded_String (Operation), Terminal => True, Generation => 1, others => <>);
            Insert_Row (Fence_Row);
            Work_Index :=
              (Kind => Event_Record, Entity_Key => To_Unbounded_String (Work_Key),
               State => To_Unbounded_String ("qualified-work-recovery-v1"),
               Payload => To_Unbounded_String (Operation), Terminal => True, Generation => 1, others => <>);
            Insert_Row (Work_Index);
         end if;
         if Authorize and then Length (Prior.Entity_Key) = 0 then
            Prior :=
              (Kind => Event_Record, Entity_Key => To_Unbounded_String (Decision_Key),
               State => To_Unbounded_String (Ada.Strings.Fixed.Trim (Checked_Now'Image, Ada.Strings.Both)),
               Payload => To_Unbounded_String
                 (Blob_Reference (To_String (Decision_JSON), "qualified-recovery-authorization-v1")),
               Terminal => True, Generation => Deadline, others => <>);
            Insert_Row (Prior);
            Store_Blob (Item, Tx, Decision_Key & ":payload", To_String (Decision_JSON), Next_Id, Status);
         end if;
         if Database.Status.Is_Ok (Status) then Status := Database.Transactions.Commit (Tx);
         else Database.Transactions.Rollback (Tx);
         end if;
         if Database.Status.Is_Ok (Status) then
            Item.Next_Id := Next_Id;
            if Authorize then Reply := Decision_JSON; end if;
            Result := Make_Result (Success);
         else Result := Database_Failure (Status, "commit independently qualified recovery authority");
         end if;
      end Commit;
   begin
      Begin_Write (Item, Tx, Result);
      if Result.Kind /= Success then return; end if;
      Checked_Now := Clock;
      Check_Subject;
      if Result.Kind /= Success then return; end if;
      Check_Failure;
      if Result.Kind /= Success then return; end if;
      Check_Authority;
      if Result.Kind /= Success then return; end if;
      Check_Context;
      if Result.Kind /= Success then return; end if;
      Check_Index (Fence_Key, "qualified-recovery-fence-v1", Fence_Row);
      if Result.Kind /= Success then return; end if;
      Check_Index (Work_Key, "qualified-work-recovery-v1", Work_Index);
      if Result.Kind /= Success then return; end if;
      if Authorize then Check_Decision; end if;
      if Result.Kind /= Success then return; end if;
      Commit;
   exception
      when Constraint_Error =>
         Refuse (Integrity_Error, "recovery authority evidence is out of range", "qm.recovery.authority-range");
   end Persist;
begin
   Reply := Null_Unbounded_String;
   Contexts.Decode (Context, Value, Result);
   if Result.Kind /= Success then return; end if;
   Canonical := To_Unbounded_String (Contexts.Encode (Value));
   Read_Integration_Context (Item, To_String (Value.Native (C.Integration_Operation)), Original_Payload, Result);
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Integration_Contexts.Decode
     (To_String (Original_Payload), Original, Result, Historical => True);
   if Result.Kind /= Success then return; end if;
   Read_Integration_Outcome (Item, To_String (Value.Native (C.Integration_Operation)), Native_Payload, Result);
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Integrations.Runner.Decode_Qualified_Outcome
     ((Status => Make_Result (Success), Document => Native_Payload, others => <>),
      Original.Native, Native_Outcome, Result);
   if Result.Kind /= Success then return; end if;
   Read (Item, To_String (Value.Work_Id), Work_Snapshot, Result);
   if Result.Kind /= Success then return; end if;
   Read (Item, "candidate:" & To_String (Value.Work_Id), Candidate_Snapshot, Result);
   if Result.Kind /= Success then return; end if;
   Read_Candidate (Item, To_String (Value.Work_Id), Candidate, Result);
   if Result.Kind /= Success then return; end if;
   Read (Item, To_String (Value.Native (C.Failure_Id)), Failure_Snapshot, Result);
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Storage.Decoding.Decode_Verification (Failure_Snapshot, Failure, Result);
   if Result.Kind /= Success then return; end if;
   Persist;
end Process_Qualified_Recovery;
