separate (Quality_Manager.Storage)
procedure Record_Qualification
  (Item : in out Store; Payload : String; Now : Interfaces.Unsigned_64;
   Digest : out Unbounded_String; Result : out Operation_Result) is
   package Q renames Quality_Manager.Qualification;
   Parsed : Q.Request;
   Verdict : Q.Decision;
   Current : Quality_Manager.Candidates.Evidence;
   Snapshot : Stored_Entity;
   Canonical : Unbounded_String;
   function Evaluation_Time return Interfaces.Unsigned_64 is
     (Interfaces.Unsigned_64'Max
        (Now, Interfaces.Unsigned_64 (Long_Long_Integer'Max
          (0, Long_Long_Integer (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock))))));

   procedure Persist is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx : Database.Transactions.Transaction;
      Work, Candidate, Lease, Existing, Receipt, Evidence : Stored_Entity;
      Typed_Work : Quality_Manager.Storage.Schema.Work_Item;
      Status : Database.Status.Result;
      Next_Id : Positive := Item.Next_Id;
      Existing_Payload : Unbounded_String;
      Id : constant String := To_String (Verdict.Digest);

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
         Result := Database_Failure (Status, "read qualification precondition");
         return False;
      end Found;

      procedure Check_Subject is
      begin
         if not Found (To_String (Parsed.Candidate.Work_Id), Work)
           or else not Found ("candidate:" & To_String (Parsed.Candidate.Work_Id), Candidate)
         then return; end if;
         if Work.Kind /= Work_Item_Record or else Work.Terminal or else To_String (Work.State) /= "CANDIDATE_VERIFYING"
           or else not Same (Candidate, Snapshot) or else Candidate.Generation /= Work.Generation
           or else To_String (Parsed.Candidate.Work_Digest) /=
             Quality_Manager.Candidates.Work_Digest (To_String (Work.Payload))
         then
            Refuse (Stale_Evidence, "candidate changed before qualification commit", "qm.qualification.current");
            return;
         end if;
         Quality_Manager.Storage.Decoding.Decode_Work (Work, Typed_Work, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         if Ada.Strings.Fixed.Trim (To_String (Typed_Work.Effective_Policy_Digest), Ada.Strings.Both) = ""
           or else To_String (Parsed.Policy_Digest) /=
           Q.Policy_Binding
             (To_String (Typed_Work.Effective_Policy_Digest), To_String (Typed_Work.Protection_Policy_Digest))
         then
            Refuse (Stale_Evidence, "qualification policy differs from immutable work", "qm.qualification.policy");
         end if;
      end Check_Subject;

      procedure Check_Fence is
         Checked_Now : constant Interfaces.Unsigned_64 := Evaluation_Time;
         Resource : constant String := "project-execution:" & Quality_Manager.Identities.Canonical_Digest
           ([Quality_Manager.Identities.Text_Value (To_String (Typed_Work.Project.Quality_Database_Id)),
             Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Typed_Work.Project.Quality_Project_Id)),
             Quality_Manager.Identities.Text_Value (To_String (Typed_Work.Project.Canonical_Path))]);
      begin
         if To_String (Parsed.Lease_Resource) /= Resource then
            Refuse (Authorization_Required, "qualification names another lease resource", "qm.qualification.resource");
            return;
         end if;
         if not Found ("lease:" & Resource, Lease) then return; end if;
         if Lease.Kind /= Lease_Record or else Lease.State /= Parsed.Lease_Owner
           or else Lease.Generation /= Parsed.Lease_Generation
           or else Interfaces.Unsigned_64'Value (To_String (Lease.Payload)) <= Checked_Now
           or else Parsed.Valid_Until > Interfaces.Unsigned_64'Value (To_String (Lease.Payload))
         then
            Refuse (Authorization_Required, "qualification project fence is stale", "qm.qualification.lease");
         end if;
      end Check_Fence;

      procedure Commit_Evidence is
      begin
         Receipt :=
           (Internal_Id => Next_Id, Kind => Verification_Record,
            Entity_Key => To_Unbounded_String ("candidate-qualification:" & Id),
            State => To_Unbounded_String ("candidate-qualified-v1"),
            Payload => To_Unbounded_String (Quality_Manager.Candidates.Qualification_Binding (Parsed.Candidate)),
            Terminal => True, Generation => 1);
         Evidence :=
           (Internal_Id => Next_Id + 1, Kind => Event_Record,
            Entity_Key => To_Unbounded_String ("qualification-evidence:" & Id),
            State => To_Unbounded_String ("candidate-qualification-v1"),
            Payload => To_Unbounded_String (Blob_Reference (To_String (Canonical), "candidate-qualification-v1")),
            Terminal => True, Generation => 1);
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Receipt);
         if Database.Status.Is_Ok (Status) then
            Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Evidence);
         end if;
         Next_Id := Next_Id + 2;
         Store_Blob (Item, Tx, "qualification-evidence:" & Id & ":payload", To_String (Canonical), Next_Id, Status);
         if Database.Status.Is_Ok (Status) then Status := Database.Transactions.Commit (Tx);
         else Database.Transactions.Rollback (Tx);
         end if;
         if Database.Status.Is_Ok (Status) then
            Item.Next_Id := Next_Id;
            Result := Make_Result (Success);
         else
            Result := Database_Failure (Status, "commit complete candidate qualification");
         end if;
      end Commit_Evidence;
   begin
      Begin_Write (Item, Tx, Result);
      if Result.Kind /= Success then return; end if;
      Q.Evaluate (Parsed, Evaluation_Time, Verdict, Result);
      if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
      Find_In_Transaction (Item, Tx, "candidate-qualification:" & Id, Existing, Status);
      if Database.Status.Is_Ok (Status) then
         Read_Qualification_In_Transaction
           (Item, Tx, Id, Quality_Manager.Candidates.Qualification_Binding (Parsed.Candidate),
            Existing_Payload, Result);
         Database.Transactions.Rollback (Tx);
         if Result.Kind = Success and then Existing_Payload /= Canonical then
            Result := Make_Result (Integrity_Error, "qualification replay content differs", "qm.qualification.replay");
         end if;
         return;
      elsif Status.Code /= Database.Status.Not_Found then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read qualification replay");
         return;
      end if;
      Check_Subject;
      if Result.Kind /= Success then return; end if;
      Check_Fence;
      if Result.Kind /= Success then return; end if;
      Check_Impact (Item, Tx, Typed_Work.Project, Parsed.Gates (Q.Impact), Result);
      if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
      Commit_Evidence;
   exception
      when Constraint_Error =>
         Refuse (Integrity_Error, "qualification lease or identity is out of range", "qm.qualification.range");
   end Persist;
begin
   Digest := Null_Unbounded_String;
   Q.Decode (Payload, Parsed, Result);
   if Result.Kind /= Success then return; end if;
   Q.Evaluate (Parsed, Evaluation_Time, Verdict, Result);
   if Result.Kind /= Success then return; end if;
   Canonical := To_Unbounded_String (Q.Encode (Parsed));
   if Length (Canonical) > 16_384 then
      Result := Make_Result (Resource_Limit, "complete qualification exceeds storage bound", "qm.qualification.limit");
      return;
   end if;
   Read (Item, "candidate:" & To_String (Parsed.Candidate.Work_Id), Snapshot, Result);
   if Result.Kind /= Success then return; end if;
   Read_Candidate (Item, To_String (Parsed.Candidate.Work_Id), Current, Result);
   if Result.Kind /= Success then return; end if;
   if not Quality_Manager.Candidates.Preserves (Current, Parsed.Candidate) then
      Result := Make_Result (Stale_Evidence, "qualification substitutes retained candidate evidence",
                             "qm.qualification.retained");
      return;
   end if;
   Persist;
   if Result.Kind = Success then Digest := Verdict.Digest; end if;
end Record_Qualification;
