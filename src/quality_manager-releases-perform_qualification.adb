separate (Quality_Manager.Releases)
procedure Perform_Qualification
  (Item             : in out Context;
   Quality          : Quality_Manager.Integrations.Quality.Adapter;
   Release_Id       : String;
   Alire_Executable : String;
   Git_Executable   : String;
   Decision         : out Qualification_Decision;
   Result           : out Operation_Result;
   Attempt          : Positive) is
   Candidate  : Quality_Manager.Storage.Schema.Release;
   Assessment, Final_Assessment : Quality_Manager.Verification.Assessment_Evidence;
   Checks     : Check_Results;
   References : Evidence_References;
begin
   Decision := (others => <>);
   if not Integrations.Processes.Fence_Allows_Execution then
      Result := Make_Result (Interrupted, "release coordinator ownership lost", "qm.release.lease-lost");
      return;
   end if;
   Load_Release (Item, Release_Id, Candidate, Result);
   if Result.Kind /= Success then
      return;
   end if;
   Validate_Committed_Source
     (Git_Executable, To_String (Candidate.Project.Canonical_Path), To_String (Candidate.Candidate_Commit), Result);
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Verification.Establish_Assessment
     (Item.Database.all, Quality,
      (Operation => Qualification_Operation
         (Release_Id, Candidate.Generation, "assessment", Attempt),
       Work_Id => To_Unbounded_String ("release:" & Release_Id),
       Project => Candidate.Project,
       Project_Selector => To_Unbounded_String
         (Ada.Strings.Fixed.Trim
            (Positive'Image (Candidate.Project.Quality_Project_Id), Ada.Strings.Both)),
       Profile => To_Unbounded_String ("release"),
       Candidate_Source => Candidate.Source_Digest,
       Policy_Fingerprint => Candidate.Policy_Digest,
       Toolchain_Fingerprint => Candidate.Toolchain),
      Assessment, Result);
   if Result.Kind /= Success then
      return;
   elsif not Matches_Candidate (Assessment, Candidate) then
      Result := Make_Result
        (Stale_Evidence, "initial assessment does not represent the exact release candidate",
         "qm.release.initial-identity");
      return;
   end if;
   Run_Local_Checks_With_Tools
     (Item, Qualification_Operation (Release_Id, Candidate.Generation, "local-checks", Attempt),
      To_String (Candidate.Project.Canonical_Path),
      To_String (Candidate.Candidate_Commit), To_String (Candidate.Source_Digest),
      To_String (Candidate.Release_Config), Assessment.Coverage_Basis_Points,
      Assessment.Proof_Applicable, Alire_Executable, Git_Executable, Checks, Result);
   if Result.Kind /= Success then
      return;
   end if;
   Quality_Manager.Verification.Establish_Assessment
     (Item.Database.all, Quality,
      (Operation => Qualification_Operation
         (Release_Id, Candidate.Generation, "post-check-assessment", Attempt),
       Work_Id => To_Unbounded_String ("release:" & Release_Id & ":post-check"),
       Project => Candidate.Project,
       Project_Selector => To_Unbounded_String
         (Ada.Strings.Fixed.Trim
            (Positive'Image (Candidate.Project.Quality_Project_Id), Ada.Strings.Both)),
       Profile => To_Unbounded_String ("release"),
       Candidate_Source => Candidate.Source_Digest,
       Policy_Fingerprint => Candidate.Policy_Digest,
       Toolchain_Fingerprint => Candidate.Toolchain),
      Final_Assessment, Result);
   if Result.Kind /= Success then
      return;
   elsif not Matches_Candidate (Final_Assessment, Candidate) then
      Result := Make_Result
        (Stale_Evidence,
         "post-check assessment no longer represents the exact release candidate",
         "qm.release.post-check-identity");
      return;
   end if;
   Validate_Committed_Source
     (Git_Executable, To_String (Candidate.Project.Canonical_Path), To_String (Candidate.Candidate_Commit), Result);
   if Result.Kind /= Success then return; end if;
   if Final_Assessment.Proof_Applicable and then not Checks.Proof_Applicable then
      Result := Make_Result
        (Stale_Evidence, "proof applicability changed after local checks; authorize a new qualification attempt",
         "qm.release.proof-applicability");
      return;
   end if;
   if Final_Assessment.Assessment_Id = Assessment.Assessment_Id
     and then (Final_Assessment.Coverage_Basis_Points /= Assessment.Coverage_Basis_Points
               or else Final_Assessment.Proof_Applicable /= Assessment.Proof_Applicable)
   then
      Result := Make_Result
        (Incompatible_Contract, "assessment measurements changed without a new assessment identity",
         "qm.release.assessment-identity");
      return;
   end if;
   Evaluate (Item, Release_Id, Final_Assessment, Checks, References, Decision, Result,
             Initial_Assessment_Id => Assessment.Assessment_Id, Qualification_Attempt => Attempt);
end Perform_Qualification;
