separate (Quality_Manager.Storage)
procedure Read_Qualification_In_Transaction
  (Item : in out Store; Tx : in out Database.Transactions.Transaction;
   Digest, Expected_Binding : String; Payload : out Unbounded_String; Result : out Operation_Result) is
   package Q renames Quality_Manager.Qualification;
   Receipt, Evidence : Stored_Entity;
   Status : Database.Status.Result;
   Decoded : Q.Request;
   Verdict : Q.Decision;
   Encoded : Unbounded_String;

   function Valid_Headers return Boolean is
     (Receipt.Kind = Verification_Record and then Receipt.Terminal and then Receipt.Generation = 1
      and then To_String (Receipt.State) = "candidate-qualified-v1"
      and then Evidence.Kind = Event_Record and then Evidence.Terminal and then Evidence.Generation = 1
      and then To_String (Evidence.State) = "candidate-qualification-v1");
begin
   Payload := Null_Unbounded_String;
   Find_In_Transaction (Item, Tx, "candidate-qualification:" & Digest, Receipt, Status);
   if not Database.Status.Is_Ok (Status) then
      Result := Database_Failure (Status, "read complete qualification receipt");
      return;
   end if;
   Find_In_Transaction (Item, Tx, "qualification-evidence:" & Digest, Evidence, Status);
   if not Database.Status.Is_Ok (Status) then
      Result := Database_Failure (Status, "read complete qualification evidence");
      return;
   elsif not Valid_Headers then
      Result := Make_Result (Integrity_Error, "qualification headers disagree", "qm.qualification.headers");
      return;
   end if;
   Read_Blob (Item, Tx, "qualification-evidence:" & Digest & ":payload", To_String (Evidence.Payload),
              "candidate-qualification-v1", Encoded, Result);
   if Result.Kind /= Success then return; end if;
   Q.Decode (To_String (Encoded), Decoded, Result);
   if Result.Kind /= Success then return; end if;
   Q.Evaluate (Decoded, Decoded.Checked_At, Verdict, Result);
   if Result.Kind /= Success then return; end if;
   if To_String (Verdict.Digest) /= Digest
     or else To_String (Receipt.Payload) /= Quality_Manager.Candidates.Qualification_Binding (Decoded.Candidate)
     or else (Expected_Binding /= "" and then To_String (Receipt.Payload) /= Expected_Binding)
     or else To_String (Encoded) /= Q.Encode (Decoded)
   then
      Result := Make_Result (Integrity_Error, "qualification evidence identity differs", "qm.qualification.identity");
      return;
   end if;
   Payload := Encoded;
end Read_Qualification_In_Transaction;
