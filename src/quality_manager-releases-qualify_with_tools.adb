separate (Quality_Manager.Releases)
procedure Qualify_With_Tools
  (Item : in out Context; Quality : Quality_Manager.Integrations.Quality.Adapter;
   Release_Id, Alire_Executable, Git_Executable : String;
   Decision : out Qualification_Decision; Result : out Operation_Result;
   Qualification_Attempt : Natural := 0) is
   Candidate : Quality_Manager.Storage.Schema.Release;
   Attempt : Positive;
   Stored : Quality_Manager.Storage.Stored_Entity;
   Outcome, Saved : Operation_Result;
   References : Evidence_References;
   Chain : Unbounded_String;
   Qualified_Attempt : Positive;
begin
   Decision := (others => <>);
   if not Integrations.Processes.Fence_Allows_Execution then
      Result := Make_Result (Interrupted, "release coordinator ownership lost", "qm.release.lease-lost");
      return;
   end if;
   Load_Release (Item, Release_Id, Candidate, Result);
   if Result.Kind /= Success then return; end if;
   Begin_Qualification_Attempt (Item, Release_Id, "", Attempt, Result);
   if Result.Kind /= Success then return; end if;
   if Qualification_Attempt /= 0 and then Qualification_Attempt /= Attempt then
      Result := Make_Result (Authorization_Required, "qualification attempt is not the selected authorization",
                             "qm.release.attempt-authorization");
      return;
   end if;
   Storage.Read
     (Item.Database.all, Attempt_Key (Release_Id, Candidate.Generation, Attempt) & ":result", Stored, Result);
   if Result.Kind = Success then
      if Stored.Kind /= Storage.Release_Record or else not Stored.Terminal then
         Result := Make_Result (Integrity_Error, "qualification outcome is invalid", "qm.release.attempt");
         return;
      end if;
      Result := Make_Result (Result_Kind'Value (To_String (Stored.State)),
                            JSON_String (To_String (Stored.Payload), "diagnostic"),
                            JSON_String (To_String (Stored.Payload), "code"));
      Decision.Qualified := JSON_Boolean (To_String (Stored.Payload), "qualified");
      Decision.Bundle_Digest := To_Unbounded_String (JSON_String (To_String (Stored.Payload), "bundle_digest"));
      if (Result.Kind = Success) /= Decision.Qualified
        or else (Decision.Qualified and then Length (Decision.Bundle_Digest) /= 64)
        or else (Decision.Qualified and then Candidate.State /= Model.Verified)
      then
         Decision.Qualified := False;
         Result := Make_Result (Integrity_Error, "inconsistent qualification outcome", "qm.release.attempt");
         return;
      end if;
      if Decision.Qualified then
         Read_Qualified_Attempt (Item, Candidate, Qualified_Attempt, Saved);
         if Saved.Kind /= Success or else Qualified_Attempt /= Attempt then
            Decision.Qualified := False;
            Result := Make_Result (Integrity_Error, "qualification outcome has no matching evidence attempt",
                                   "qm.release.qualified-attempt");
            return;
         end if;
         Validate_Committed_Source
           (Git_Executable, To_String (Candidate.Project.Canonical_Path),
            To_String (Candidate.Candidate_Commit), Result);
         if Result.Kind = Success then
            Resolve_Provenance (Item, Candidate, References, Chain, False, Result);
         end if;
         if Result.Kind /= Success then Decision.Qualified := False; end if;
      end if;
      return;
   elsif Result.Kind /= Not_Found then return; end if;
   Perform_Qualification (Item, Quality, Release_Id, Alire_Executable, Git_Executable, Decision, Outcome, Attempt);
   if not Integrations.Processes.Fence_Allows_Execution then
      Decision.Qualified := False;
      Result := Make_Result (Interrupted, "release coordinator ownership lost", "qm.release.lease-lost");
      return;
   end if;
   if Outcome.Kind in Not_Ready | Authorization_Required | Interrupted then
      Result := Outcome;
      return;
   end if;
   Stored :=
     (Internal_Id => 1, Kind => Storage.Release_Record,
      Entity_Key => To_Unbounded_String (Attempt_Key (Release_Id, Candidate.Generation, Attempt) & ":result"),
      State => To_Unbounded_String (Result_Kind'Image (Outcome.Kind)),
      Payload => To_Unbounded_String
        ("{""qualified"":" & B (Decision.Qualified) & ",""bundle_digest"":" & Q (To_String (Decision.Bundle_Digest))
         & ",""diagnostic"":" & Q (Message (Outcome))
         & ",""code"":" & Q (Diagnostic_Strings.To_String (Outcome.Upstream_Code)) & "}"),
      Terminal => True, Generation => 1);
   Storage.Put (Item.Database.all, Stored, Saved);
   Result := (if Saved.Kind = Success then Outcome else Saved);
exception
   when Constraint_Error =>
      Result := Make_Result (Incompatible_Contract, "unknown qualification outcome", "qm.release.attempt-state");
end Qualify_With_Tools;
