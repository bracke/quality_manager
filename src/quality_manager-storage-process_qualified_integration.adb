with GNAT.SHA256;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Integration_Contexts;
with Quality_Manager.Policies;
with Quality_Manager.Protection;

separate (Quality_Manager.Storage)
procedure Process_Qualified_Integration
  (Item : in out Store; Context : String; Now : Interfaces.Unsigned_64; Authorize : Boolean;
   Reply : out Unbounded_String; Result : out Operation_Result) is
   package C renames Quality_Manager.Integration_Contracts;
   package Contexts renames Quality_Manager.Integration_Contexts;
   package P renames Quality_Manager.Policies;
   package R renames Quality_Manager.Protection;
   package Q renames Quality_Manager.Qualification;
   use Quality_Manager.Identities;
   use type P.Permission;
   Value : Contexts.Context;
   Candidate : Quality_Manager.Candidates.Evidence;
   Work_Snapshot, Candidate_Snapshot : Stored_Entity;
   Canonical : Unbounded_String;

   function Clock return Interfaces.Unsigned_64 is
     (Interfaces.Unsigned_64'Max
        (Now, Interfaces.Unsigned_64 (Long_Long_Integer'Max
          (0, Long_Long_Integer (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock))))));

   procedure Persist is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx : Database.Transactions.Transaction;
      Status : Database.Status.Result;
      Work, Current, Lease, Retained, Fence_Row, Prior, Work_Index : Stored_Entity;
      Typed_Work : Quality_Manager.Storage.Schema.Work_Item;
      Packet : Q.Request;
      Verdict : Q.Decision;
      Protected_Decision : R.Decision;
      Effective : P.Policy_Set;
      Qualification_Payload, Previous, Decision_JSON : Unbounded_String;
      Checked_Now, Deadline, Grant_Deadline : Interfaces.Unsigned_64;
      Next_Id : Positive := Item.Next_Id;
      Operation : constant String := To_String (Value.Native (C.Integration_Operation));
      Context_Key : constant String := "integration-context:" & Operation;
      Decision_Key : constant String := "integration-authorization:" & Operation;
      Work_Key : constant String := "integration-work:" & Canonical_Digest
        ([Text_Value (To_String (Value.Work_Id)), Text_Value (To_String (Value.Native (C.Qualification)))]);
      Fence_Key : constant String := "integration-fence:" & Canonical_Digest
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
         Result := Database_Failure (Status, "read qualified integration precondition");
         return False;
      end Found;

      function Native_Matches return Boolean is
        (C.Matches_Candidate (Value.Native, Candidate, To_String (Typed_Work.Project.Canonical_Path)));

      procedure Check_Dispatch is
         Row : Stored_Entity;
         Mapping : Quality_Manager.Storage.Schema.Dispatch;
      begin
         if not Found ("active-dispatch:" & To_String (Typed_Work.Global_Remediation), Row) then return; end if;
         Quality_Manager.Storage.Decoding.Decode_Active_Dispatch
           (Row, To_String (Typed_Work.Global_Remediation), Mapping, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if Mapping.Work_Id /= Typed_Work.Work_Id or else Mapping.Native_Task_Id /= Candidate.Native.Task_Id
           or else Mapping.Improve_Task.Plan_Id /= Typed_Work.Improve_Plan_Id
           or else Natural (Mapping.Improve_Task.Revision) /= Typed_Work.Improve_Revision
           or else Mapping.Improve_Task.Task_Id /= Typed_Work.Improve_Task_Id
         then
            Refuse (Integrity_Error, "qualified integration dispatch changed", "qm.integration.dispatch");
         end if;
      end Check_Dispatch;

      procedure Check_Subject is
      begin
         if not Found (To_String (Value.Work_Id), Work)
           or else not Found ("candidate:" & To_String (Value.Work_Id), Current)
         then return; end if;
         if not Same (Work, Work_Snapshot) or else not Same (Current, Candidate_Snapshot)
           or else Work.Kind /= Work_Item_Record or else Work.Terminal
           or else To_String (Work.State) /= "AWAITING_INTEGRATION"
         then
            Refuse (Stale_Evidence, "integration candidate or work changed", "qm.integration.current");
            return;
         end if;
         Quality_Manager.Storage.Decoding.Decode_Work (Work, Typed_Work, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if not Native_Matches then
            Refuse (Stale_Evidence, "integration descriptor substitutes native provenance", "qm.integration.native");
         else
            Check_Dispatch;
         end if;
      end Check_Subject;

      procedure Check_Qualification is
      begin
         Read_Qualification_In_Transaction
           (Item, Tx, To_String (Candidate.Qualification_Digest),
            Quality_Manager.Candidates.Qualification_Binding (Candidate), Qualification_Payload, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Q.Decode (To_String (Qualification_Payload), Packet, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Q.Evaluate (Packet, Checked_Now, Verdict, Result);
         if Result.Kind = Success then
            Check_Impact (Item, Tx, Typed_Work.Project, Packet.Gates (Q.Impact), Result);
         end if;
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if To_String (Value.Native (C.Qualification_SHA256)) /= GNAT.SHA256.Digest (To_String (Qualification_Payload))
           or else Value.Native (C.Coordinator_Policy) /= Packet.Policy_Digest
           or else Value.Native (C.Lease_Resource) /= Packet.Lease_Resource
           or else Value.Native (C.Lease_Owner) /= Packet.Lease_Owner
           or else Interfaces.Unsigned_64'Value (To_String (Value.Native (C.Fence))) /= Packet.Lease_Generation
         then
            Refuse (Stale_Evidence, "integration substitutes qualification evidence or fence",
                    "qm.integration.evidence");
            return;
         end if;
         Deadline := Interfaces.Unsigned_64'Min (Verdict.Valid_Until, Checked_Now + 300);
      end Check_Qualification;

      procedure Check_Lease is
         Resource : constant String := "project-execution:" & Canonical_Digest
           ([Text_Value (To_String (Typed_Work.Project.Quality_Database_Id)),
             Number_Value (Interfaces.Unsigned_64 (Typed_Work.Project.Quality_Project_Id)),
             Text_Value (To_String (Typed_Work.Project.Canonical_Path))]);
         Expires : Interfaces.Unsigned_64;
      begin
         if To_String (Packet.Lease_Resource) /= Resource then
            Refuse (Authorization_Required, "integration names another project resource", "qm.integration.resource");
            return;
         end if;
         if not Found ("lease:" & Resource, Lease) then return; end if;
         Expires := Interfaces.Unsigned_64'Value (To_String (Lease.Payload));
         if Lease.Kind /= Lease_Record or else Lease.State /= Packet.Lease_Owner
           or else Lease.Generation /= Packet.Lease_Generation or else Expires <= Checked_Now
         then
            Refuse (Authorization_Required, "qualified project lease is stale", "qm.integration.lease");
            return;
         end if;
         Deadline := Interfaces.Unsigned_64'Min (Deadline, Expires);
      end Check_Lease;

      procedure Read_Grant
        (Id : Unbounded_String; Action, Content : String; Row : out Stored_Entity;
         Observed_At : Interfaces.Unsigned_64 := 0) is
         Rejection : Stored_Entity;
         Expires_At : Interfaces.Unsigned_64;
      begin
         if Length (Id) = 0 then
            Refuse (Authorization_Required, "exact integration approval is missing", "qm.integration.approval");
            return;
         end if;
         if not Found ("approval:" & To_String (Id), Row) then return; end if;
         Find_In_Transaction (Item, Tx, "approval-rejection:" & To_String (Id), Rejection, Status);
         if Database.Status.Is_Ok (Status) then
            Refuse (Authorization_Required, "integration approval was revoked", "qm.integration.revoked");
            return;
         elsif Status.Code /= Database.Status.Not_Found then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read integration revocation");
            return;
         end if;
         R.Validate_Grant
           (Row, Typed_Work, Action, Content, To_String (Effective.Digest), Checked_Now, Expires_At, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if Observed_At > 0 then
            declare
               Approval : Quality_Manager.Storage.Schema.Approval;
            begin
               Quality_Manager.Storage.Decoding.Decode_Approval (Row, Approval, Result);
               if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
               if Approval.Created_At > Observed_At then
                  Refuse (Stale_Evidence, "grant postdates independent protection evidence",
                          "qm.integration.grant-origin");
                  return;
               end if;
            end;
         end if;
         Deadline := Interfaces.Unsigned_64'Min (Deadline, Expires_At);
         Grant_Deadline := (if Grant_Deadline = 0 then Expires_At
                            else Interfaces.Unsigned_64'Min (Grant_Deadline, Expires_At));
      end Read_Grant;

      procedure Check_Protection is
         Evidence : Unbounded_String;
         Grant : Stored_Entity;
      begin
         Effective := R.Effective_Policy (Value.Global_Policy, Value.Project_Policy);
         R.Assess (Typed_Work, Candidate, Value.Baseline, Value.Proposed,
                   Value.Global_Policy, Value.Project_Policy, Protected_Decision, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Evidence := To_Unbounded_String (Canonical_Digest
           ([Text_Value ("qm-protected-decision-v1"), Text_Value (To_String (Protected_Decision.Request_Digest)),
             Number_Value (Packet.Gates (Q.Protection).Observed_At)]));
         Grant_Deadline := 0;
         for Action in P.Action_Kind loop
            if Protected_Decision.Required (Action) then
               Read_Grant (Value.Grants (Action), R.Action_Name (Action),
                           To_String (Protected_Decision.Request_Digest), Grant,
                           Packet.Gates (Q.Protection).Observed_At);
               if Result.Kind /= Success then return; end if;
               Evidence := To_Unbounded_String (Canonical_Digest
                 ([Text_Value (To_String (Evidence)), Text_Value (R.Action_Name (Action)),
                   Text_Value (To_String (Grant.Entity_Key)), Text_Value (To_String (Grant.Payload))]));
            elsif Length (Value.Grants (Action)) /= 0 then
               Refuse (Invalid_Request, "unrelated integration protection grant", "qm.integration.extra-grant");
               return;
            end if;
         end loop;
         Evidence := To_Unbounded_String (Canonical_Digest
           ([Text_Value (To_String (Evidence)), Number_Value (Grant_Deadline)]));
         if Evidence /= Packet.Gates (Q.Protection).Evidence_Digest
           or else Protected_Decision.Request_Digest /= Packet.Gates (Q.Protection).Evidence_Id
         then
            Refuse (Stale_Evidence, "protected inputs differ from independent qualification",
                    "qm.integration.protection-binding");
         end if;
      end Check_Protection;

      procedure Check_Integration_Grant is
         Grant : Stored_Entity;
      begin
         if Effective.Permissions (P.Integrate_Conflict_Free_Changes) = P.Denied then
            Refuse (Authorization_Required, "integration is denied by effective policy", "qm.integration.denied");
         else
            Read_Grant (Value.Integration_Approval, "qualified-integration-v1", C.Request_Digest (Value.Native), Grant);
         end if;
      end Check_Integration_Grant;

      procedure Check_Context is
      begin
         Find_In_Transaction (Item, Tx, Context_Key, Retained, Status);
         if Database.Status.Is_Ok (Status) then
            Context_Found := True;
            if Retained.Kind /= Event_Record or else not Retained.Terminal or else Retained.Generation /= 1
              or else To_String (Retained.State) /= "integration-context-v1"
            then
               Refuse (Integrity_Error, "integration context headers disagree", "qm.integration.context-header");
               return;
            end if;
            Read_Blob (Item, Tx, Context_Key & ":payload", To_String (Retained.Payload), "integration-context-v1",
                       Previous, Result, Contexts.Maximum_Bytes);
            if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
            if Previous /= Canonical then
               Refuse (Integrity_Error, "integration operation reused for another context",
                       "qm.integration.context-replay");
            end if;
         elsif Status.Code /= Database.Status.Not_Found then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read integration context replay");
         elsif Authorize then
            Refuse (Authorization_Required, "integration has no independently prepared context",
                    "qm.integration.intent");
         end if;
      end Check_Context;

      procedure Check_Fence_Use is
      begin
         Find_In_Transaction (Item, Tx, Fence_Key, Fence_Row, Status);
         if Database.Status.Is_Ok (Status) then
            if Fence_Row.Kind /= Event_Record or else not Fence_Row.Terminal or else Fence_Row.Generation /= 1
              or else To_String (Fence_Row.State) /= "qualified-integration-fence-v1"
              or else To_String (Fence_Row.Payload) /= Operation
            then
               Refuse (Authorization_Required, "qualified fence belongs to another integration",
                       "qm.integration.fence-use");
            end if;
         elsif Status.Code /= Database.Status.Not_Found then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read qualified fence use");
         elsif Context_Found then
            Refuse (Integrity_Error, "prepared integration fence history is missing", "qm.integration.fence-history");
         end if;
      end Check_Fence_Use;

      procedure Check_Work_Index is
      begin
         Find_In_Transaction (Item, Tx, Work_Key, Work_Index, Status);
         if Database.Status.Is_Ok (Status) then
            if Work_Index.Kind /= Event_Record or else not Work_Index.Terminal or else Work_Index.Generation /= 1
              or else To_String (Work_Index.State) /= "qualified-work-integration-v1"
              or else To_String (Work_Index.Payload) /= Operation
            then
               Refuse (Integrity_Error, "work qualification belongs to another integration",
                       "qm.integration.work-index");
            end if;
         elsif Status.Code /= Database.Status.Not_Found then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read exact prepared work integration");
         elsif Context_Found then
            Refuse (Integrity_Error, "prepared work integration reference is missing", "qm.integration.work-index");
         end if;
      end Check_Work_Index;

      function Decision_Identity (Issued, Expires : Interfaces.Unsigned_64) return String is
        (Canonical_Digest
           ([Text_Value ("qm-qualified-integration-authorization-v1"), Text_Value (C.Request_Digest (Value.Native)),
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
            Result := Database_Failure (Status, "read integration decision replay");
            return;
         end if;
         Issued := Interfaces.Unsigned_64'Value (To_String (Prior.State));
         Expires := Prior.Generation;
         if Prior.Kind /= Event_Record or else not Prior.Terminal or else Issued = 0 or else Issued > Checked_Now
           or else Expires <= Checked_Now or else Expires > Deadline
           or else Ada.Strings.Fixed.Trim (Issued'Image, Ada.Strings.Both) /= To_String (Prior.State)
         then
            Refuse (Stale_Evidence, "original integration decision is expired or invalid",
                    "qm.integration.decision-time");
            return;
         end if;
         Read_Blob (Item, Tx, Decision_Key & ":payload", To_String (Prior.Payload),
                    "qualified-integration-authorization-v1", Decision_JSON, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if To_String (Decision_JSON) /=
           C.Encode_Authorization (Value.Native, Issued, Expires, Decision_Identity (Issued, Expires))
         then
            Refuse (Integrity_Error, "immutable integration decision differs", "qm.integration.decision-replay");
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
            Refuse (Stale_Evidence, "authority expired before durable admission", "qm.integration.commit-time");
            return;
         end if;
         Status := Database.Status.Success;
         if not Context_Found then
            Retained :=
              (Kind => Event_Record, Entity_Key => To_Unbounded_String (Context_Key),
               State => To_Unbounded_String ("integration-context-v1"),
               Payload => To_Unbounded_String (Blob_Reference (To_String (Canonical), "integration-context-v1")),
               Terminal => True, Generation => 1, others => <>);
            Insert_Row (Retained);
            Store_Blob (Item, Tx, Context_Key & ":payload", To_String (Canonical), Next_Id, Status);
            Fence_Row :=
              (Kind => Event_Record, Entity_Key => To_Unbounded_String (Fence_Key),
               State => To_Unbounded_String ("qualified-integration-fence-v1"),
               Payload => To_Unbounded_String (Operation), Terminal => True, Generation => 1, others => <>);
            Insert_Row (Fence_Row);
            Work_Index :=
              (Kind => Event_Record, Entity_Key => To_Unbounded_String (Work_Key),
               State => To_Unbounded_String ("qualified-work-integration-v1"),
               Payload => To_Unbounded_String (Operation), Terminal => True, Generation => 1, others => <>);
            Insert_Row (Work_Index);
         end if;
         if Authorize and then Length (Prior.Entity_Key) = 0 then
            Prior :=
              (Kind => Event_Record, Entity_Key => To_Unbounded_String (Decision_Key),
               State => To_Unbounded_String (Ada.Strings.Fixed.Trim (Checked_Now'Image, Ada.Strings.Both)),
               Payload => To_Unbounded_String
                 (Blob_Reference (To_String (Decision_JSON), "qualified-integration-authorization-v1")),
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
         else Result := Database_Failure (Status, "commit independently qualified integration authority");
         end if;
      end Commit;
   begin
      Begin_Write (Item, Tx, Result);
      if Result.Kind /= Success then return; end if;
      Checked_Now := Clock;
      Check_Subject;
      if Result.Kind /= Success then return; end if;
      Check_Qualification;
      if Result.Kind /= Success then return; end if;
      Check_Lease;
      if Result.Kind /= Success then return; end if;
      Check_Protection;
      if Result.Kind /= Success then return; end if;
      Check_Integration_Grant;
      if Result.Kind /= Success then return; end if;
      Check_Context;
      if Result.Kind /= Success then return; end if;
      Check_Fence_Use;
      if Result.Kind /= Success then return; end if;
      Check_Work_Index;
      if Result.Kind /= Success then return; end if;
      if Authorize then Check_Decision; end if;
      if Result.Kind /= Success then return; end if;
      Commit;
   exception
      when Constraint_Error =>
         Refuse (Integrity_Error, "integration authority evidence is out of range", "qm.integration.authority-range");
   end Persist;
begin
   Reply := Null_Unbounded_String;
   Contexts.Decode (Context, Value, Result);
   if Result.Kind /= Success then return; end if;
   Result := C.Validate (Value.Native);
   if Result.Kind /= Success then return; end if;
   if Value.Baseline.Version /= 2 or else Value.Proposed.Version /= 2
     or else Value.Native (C.Original_Source_SHA256) /= Value.Baseline.Manifest_Digest
   then
      Result := Make_Result
        (Stale_Evidence, "native original source differs from the retained exact inventory",
         "qm.integration.original-source");
      return;
   end if;
   Canonical := To_Unbounded_String (Contexts.Encode (Value));
   if Length (Canonical) > Contexts.Maximum_Bytes then
      Result := Make_Result
        (Resource_Limit, "integration context exceeds complete evidence bound", "qm.integration.limit");
      return;
   end if;
   Read (Item, To_String (Value.Work_Id), Work_Snapshot, Result);
   if Result.Kind /= Success then return; end if;
   Read (Item, "candidate:" & To_String (Value.Work_Id), Candidate_Snapshot, Result);
   if Result.Kind /= Success then return; end if;
   Read_Candidate (Item, To_String (Value.Work_Id), Candidate, Result);
   if Result.Kind /= Success then return; end if;
   Persist;
end Process_Qualified_Integration;
