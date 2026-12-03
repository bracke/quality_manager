separate (Quality_Manager.Releases)
procedure Begin_Qualification_Attempt
  (Item : in out Context; Release_Id, Authorization : String; Attempt : out Positive;
   Result : out Operation_Result) is
   Candidate : Quality_Manager.Storage.Schema.Release;
   Header, Outcome : Quality_Manager.Storage.Stored_Entity;
   Latest : Natural := 0;
   Maximum : constant Positive := 16;
   function Matches_Authorization (Payload : String) return Boolean is
      Document : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Payload, Document, Error, (Max_Depth => 8, Max_Length => 8_192,
                                    Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      if Jsonlib.Errors.Failed (Error) then raise Constraint_Error; end if;
      return Document.As_String (Document.Member (Document.Root, "authorization")) = Authorization;
   end Matches_Authorization;
begin
   Attempt := 1;
   Load_Release (Item, Release_Id, Candidate, Result);
   if Result.Kind /= Success then return; end if;
   if Authorization'Length > 256 then
      Result := Make_Result (Invalid_Request, "retry authorization is too long", "qm.release.retry-authorization");
      return;
   end if;
   for Number in 1 .. Maximum loop
      Storage.Read (Item.Database.all, Attempt_Key (Release_Id, Candidate.Generation, Number), Header, Result);
      exit when Result.Kind = Not_Found;
      if Result.Kind /= Success then return; end if;
      if JSON_Natural (To_String (Header.Payload), "qualification_contract_version") /= 4 then
         Result := Make_Result
           (Incompatible_Contract, "obsolete qualification attempt requires a new release identity",
            "qm.release.attempt-version");
         return;
      end if;
      if Header.Kind /= Storage.Release_Record or else To_String (Header.State) /= "AUTHORIZED"
        or else JSON_String (To_String (Header.Payload), "candidate_commit") /= To_String (Candidate.Candidate_Commit)
        or else JSON_String (To_String (Header.Payload), "candidate_digest") /= Candidate_Digest (Candidate)
      then
         Result := Make_Result (Integrity_Error, "qualification attempt identity mismatch", "qm.release.attempt");
         return;
      end if;
      Latest := Number;
      if Authorization /= "" and then Matches_Authorization (To_String (Header.Payload)) then
         Attempt := Number;
         Result := Make_Result (Success);
         return;
      end if;
   end loop;
   if Latest > 0 and then Authorization = "" then
      Attempt := Latest;
      Result := Make_Result (Success);
      return;
   elsif Latest > 0 then
      Storage.Read
        (Item.Database.all, Attempt_Key (Release_Id, Candidate.Generation, Latest) & ":result", Outcome, Result);
      if Result.Kind = Not_Found then
         Result := Make_Result
           (Not_Ready, "recover the active qualification attempt before retrying", "qm.release.active");
         return;
      elsif Result.Kind /= Success then return;
      elsif Outcome.Kind /= Storage.Release_Record or else not Outcome.Terminal then
         Result := Make_Result (Integrity_Error, "qualification outcome is invalid", "qm.release.attempt");
         return;
      elsif Result_Kind'Value (To_String (Outcome.State)) in Not_Ready | Authorization_Required | Interrupted then
         Result := Make_Result (Not_Ready, "qualification outcome requires reconciliation", "qm.release.active");
         return;
      elsif To_String (Outcome.State) = Result_Kind'Image (Success) then
         Result := Make_Result
           (Invalid_Request, "qualified candidates cannot be retried", "qm.release.already-qualified");
         return;
      end if;
   elsif Authorization /= "" then
      Result := Make_Result
        (Invalid_Request, "retry requires a previous failed qualification", "qm.release.no-attempt");
      return;
   end if;
   if Latest = Maximum then
      Result := Make_Result (Resource_Limit, "qualification attempt budget exhausted", "qm.release.attempt-limit");
      return;
   end if;
   Attempt := Latest + 1;
   Header :=
     (Internal_Id => 1, Kind => Storage.Release_Record,
      Entity_Key => To_Unbounded_String (Attempt_Key (Release_Id, Candidate.Generation, Attempt)),
      State => To_Unbounded_String ("AUTHORIZED"),
      Payload => To_Unbounded_String
        ("{""qualification_contract_version"":4,""candidate_commit"":" & Q (To_String (Candidate.Candidate_Commit))
         & ",""candidate_digest"":" & Q (Candidate_Digest (Candidate))
         & ",""authorization"":" & Q (if Authorization = "" then "initial-qualification" else Authorization) & "}"),
      Terminal => True, Generation => 1);
   Storage.Put (Item.Database.all, Header, Result);
exception
   when Constraint_Error | Jsonlib.Documents.Kind_Error =>
      Result := Make_Result (Incompatible_Contract, "unknown qualification outcome", "qm.release.attempt-state");
end Begin_Qualification_Attempt;
