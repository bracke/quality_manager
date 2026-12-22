with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;

separate (Quality_Manager.Storage)
procedure Read_Candidate
  (Item : in out Store;
   Work_Key : String;
   Value : out Quality_Manager.Candidates.Evidence;
   Result : out Operation_Result;
   Fence : access Candidate_Fence := null) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Work, Candidate, Event : Stored_Entity;
   Status : Database.Status.Result;
   Decoded : Quality_Manager.Candidates.Evidence;
   Payload, Audit, Qualification_Payload : Unbounded_String;

   procedure Read_Bindings is
   begin
      Find_In_Transaction (Item, Tx, Work_Key, Work, Status);
      if Database.Status.Is_Ok (Status) then
         Find_In_Transaction (Item, Tx, "candidate:" & Work_Key, Candidate, Status);
      end if;
      if not Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read exact candidate evidence");
         return;
      elsif Work.Kind /= Work_Item_Record or else Candidate.Kind /= Candidate_Record
        or else Candidate.State /= Work.State or else Candidate.Generation /= Work.Generation
      then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Integrity_Error, "candidate and work progress disagree", "qm.candidate.progress");
         return;
      end if;
      declare
         Pointer : constant String := To_String (Candidate.Payload);
         Cut : constant Natural := Ada.Strings.Fixed.Index (Pointer, String'(1 => ASCII.LF));
      begin
         if Cut = 0 then
            Database.Transactions.Rollback (Tx);
            Result := Make_Result (Integrity_Error, "candidate evidence pointer is missing", "qm.candidate.pointer");
            return;
         end if;
         Read_Blob (Item, Tx, Pointer (Pointer'First .. Cut - 1) & ":evidence", Pointer (Cut + 1 .. Pointer'Last),
                    "candidate-evidence-v1", Payload, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         Find_In_Transaction (Item, Tx, Pointer (Pointer'First .. Cut - 1), Event, Status);
         if not Database.Status.Is_Ok (Status) or else Event.Kind /= Event_Record or else not Event.Terminal then
            Database.Transactions.Rollback (Tx);
            Result := Make_Result (Integrity_Error, "candidate history is missing", "qm.candidate.history");
            return;
         end if;
         Read_Blob (Item, Tx, Pointer (Pointer'First .. Cut - 1) & ":audit", To_String (Event.Payload),
                    "candidate-audit-v1", Audit, Result);
      end;
      if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
   end Read_Bindings;
begin
   Value := (others => <>);
   if Fence /= null then Fence.all := (others => <>); end if;
   Begin_Read (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Read_Bindings;
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Candidates.Decode (To_String (Payload), Decoded, Result);
   if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
   if To_String (Decoded.Work_Id) /= Work_Key
     or else To_String (Decoded.Work_Digest) /= Quality_Manager.Candidates.Work_Digest (To_String (Work.Payload))
   then
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Integrity_Error, "candidate belongs to different work", "qm.candidate.work-binding");
      return;
   end if;
   Result := Quality_Manager.Candidates.Validate
     (Decoded, Quality_Manager.Model.Work_State'Value (To_String (Work.State)));
   if Result.Kind = Success and then To_String (Work.State) in "CANDIDATE_QUALIFIED" | "AWAITING_INTEGRATION" |
     "AWAITING_ASSESSMENT" | "VERIFYING" | "VERIFIED" | "INTEGRATION_RECOVERY"
   then
      Read_Qualification_In_Transaction
        (Item, Tx, To_String (Decoded.Qualification_Digest),
         Quality_Manager.Candidates.Qualification_Binding (Decoded), Qualification_Payload, Result);
   end if;
   Database.Transactions.Rollback (Tx);
   if Result.Kind = Success and then Fence /= null then
      declare
         Doc : Jsonlib.Documents.Document;
         Error : Jsonlib.Errors.Error_Info;
         function Field (Name : String) return String is (Doc.As_String (Doc.Member (Doc.Root, Name)));
      begin
         Jsonlib.Parsers.Parse
           (To_String (Audit), Doc, Error, (Max_Depth => 16, Max_Length => 1_048_576,
                                          Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
         if Jsonlib.Errors.Failed (Error) or else Doc.Length (Doc.Root) /= 4
           or else Field ("lease_owner") = ""
           or else Interfaces.Unsigned_64'Value (Field ("lease_generation")) = 0
           or else Ada.Strings.Fixed.Index (To_String (Audit), ",""evidence"":" & To_String (Payload) & "}") = 0
         then
            Result := Make_Result (Integrity_Error, "invalid candidate event fence", "qm.candidate.history");
            return;
         end if;
         Fence.all := (To_Unbounded_String (Field ("cause")), To_Unbounded_String (Field ("lease_owner")),
                       Interfaces.Unsigned_64'Value (Field ("lease_generation")));
      end;
   end if;
   if Result.Kind = Success then Value := Decoded; end if;
exception
   when Constraint_Error =>
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Incompatible_Contract, "unsupported candidate work state", "qm.candidate.state");
end Read_Candidate;
