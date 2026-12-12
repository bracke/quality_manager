with Quality_Manager.Identities;
with Quality_Manager.Model;

package body Quality_Manager.Qualification is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Identities;
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;

   function Present (Value : Text) return Boolean is
      Image : constant String := To_String (Value);
   begin
      return Image'Length in 1 .. 1_024 and then
        (for all Byte of Image => Byte >= ' ' and then Byte /= ASCII.DEL)
        and then (for some Byte of Image => Byte /= ' ');
   end Present;

   function SHA256 (Value : Text) return Boolean is
      Image : constant String := To_String (Value);
   begin
      return Image'Length = 64 and then (for all Byte of Image => Byte in '0' .. '9' | 'a' .. 'f');
   end SHA256;

   function Expected_Producer (Gate : Gate_Kind) return Producer_Kind is
     (case Gate is
         when Native => Native_Verifier,
         when Freshness => Source_Owner,
         when Scope => Improve_Scope,
         when Protection => Protection_Evaluator,
         when Target => Improve_Acceptance,
         when Regression => Quality_Comparison,
         when Impact => Dependency_Qualifier);

   function Policy_Binding (Effective_Policy : String) return String is
     (Canonical_Digest ([Text_Value ("qm-qualification-policy-v1"), Text_Value (Effective_Policy)]));

   function Policy_Binding (Quality_Policy, Protection_Policy : String) return String is
     (if Protection_Policy = "" then Policy_Binding (Quality_Policy) else
        Canonical_Digest
          ([Text_Value ("qm-qualification-policy-v2"), Text_Value (Quality_Policy), Text_Value (Protection_Policy)]));

   function Unqualified_Progress (Value : Quality_Manager.Candidates.Evidence) return Boolean is
     (Length (Value.Qualification_Digest) = 0 and then Length (Value.Integration_Operation) = 0
      and then Length (Value.Integrated_Native_Source) = 0 and then Length (Value.Final_Verification) = 0);

   function Witness_Digest (Gate : Gate_Kind; Value : Witness) return String is
     (Canonical_Digest
        ([Text_Value ("qm-candidate-witness-v1"), Text_Value (Gate'Image),
          Number_Value (Interfaces.Unsigned_64 (Value.Version)), Text_Value (Value.Producer'Image),
          Text_Value (Value.State'Image), Text_Value (To_String (Value.Subject_Digest)),
          Text_Value (To_String (Value.Policy_Digest)), Text_Value (To_String (Value.Evidence_Id)),
          Text_Value (To_String (Value.Evidence_Digest)), Number_Value (Value.Observed_At),
          Number_Value (Value.Valid_Until)]));

   function Request_Digest (Value : Request) return String is
      Digest : Text := To_Unbounded_String (Canonical_Digest
        ([Text_Value ("qm-candidate-qualification-v1"), Number_Value (Interfaces.Unsigned_64 (Value.Version)),
          Text_Value (Quality_Manager.Candidates.Qualification_Binding (Value.Candidate)),
          Text_Value (To_String (Value.Policy_Digest)), Text_Value (To_String (Value.Lease_Resource)),
          Text_Value (To_String (Value.Lease_Owner)), Number_Value (Value.Lease_Generation),
          Number_Value (Value.Checked_At), Number_Value (Value.Valid_Until)]));
   begin
      for Gate in Gate_Kind loop
         Digest := To_Unbounded_String (Canonical_Digest
           ([Text_Value (To_String (Digest)), Text_Value (Witness_Digest (Gate, Value.Gates (Gate)))]));
      end loop;
      return To_String (Digest);
   end Request_Digest;

   function Validate_Envelope (Value : Request; Now : Interfaces.Unsigned_64) return Operation_Result is
      Candidate_Result : constant Operation_Result := Quality_Manager.Candidates.Validate
        (Value.Candidate, Quality_Manager.Model.Candidate_Verifying);
   begin
      if Value.Version /= 1 then
         return Make_Result (Incompatible_Contract, "unsupported qualification request", "qm.qualification.version");
      elsif Candidate_Result.Kind /= Success then
         return Candidate_Result;
      elsif not Unqualified_Progress (Value.Candidate) then
         return Make_Result (Invalid_Request, "qualification input already contains later progress",
                             "qm.qualification.progress");
      elsif not Value.Candidate.Target_Satisfied then
         return Make_Result
           (Negative_Result, "preliminary candidate acceptance did not pass", "qm.qualification.target");
      elsif not SHA256 (Value.Policy_Digest) or else not Present (Value.Lease_Resource)
        or else not Present (Value.Lease_Owner) or else Value.Lease_Generation = 0
      then
         return Make_Result (Not_Ready, "exact qualification policy or fence is missing", "qm.qualification.fence");
      elsif Value.Checked_At > Now or else Value.Valid_Until <= Now or else Value.Valid_Until <= Value.Checked_At then
         return Make_Result (Stale_Evidence, "qualification envelope is not current", "qm.qualification.time");
      end if;
      return Make_Result (Success);
   end Validate_Envelope;

   function Check_Witness
     (Gate : Gate_Kind; Value : Witness; Subject, Policy : Text;
      Checked_At, Now : Interfaces.Unsigned_64) return Operation_Result is
   begin
      if Value.Version /= 1 then
         return Make_Result (Incompatible_Contract, "unsupported qualification witness", "qm.qualification.witness");
      elsif Value.Producer /= Expected_Producer (Gate) then
         return Make_Result (Not_Ready, "required independent gate producer is absent", "qm.qualification.producer");
      elsif not Present (Value.Evidence_Id) or else not SHA256 (Value.Evidence_Digest) then
         return Make_Result
           (Not_Ready, "inspectable independent gate evidence is missing", "qm.qualification.evidence");
      elsif Value.Subject_Digest /= Subject or else Value.Policy_Digest /= Policy then
         return Make_Result
           (Stale_Evidence, "gate evidence binds another candidate or policy", "qm.qualification.binding");
      elsif Value.Observed_At > Checked_At or else Value.Valid_Until <= Now
        or else Value.Valid_Until <= Value.Observed_At
      then
         return Make_Result
           (Stale_Evidence, "gate observation is outside its validity window", "qm.qualification.expiry");
      end if;
      case Value.State is
         when Satisfied => return Make_Result (Success);
         when Rejected =>
            return Make_Result (Negative_Result, "independent gate rejected candidate", "qm.qualification.rejected");
         when Missing_Evidence | Unresolved =>
            return Make_Result (Not_Ready, "mandatory gate is absent or unresolved", "qm.qualification.unresolved");
      end case;
   end Check_Witness;

   procedure Evaluate
     (Value : Request; Now : Interfaces.Unsigned_64; Verdict : out Decision; Result : out Operation_Result) is
      Subject : constant Text :=
        To_Unbounded_String (Quality_Manager.Candidates.Qualification_Binding (Value.Candidate));
      First_Failure : Operation_Result := Make_Result (Success);
      Expiry : Interfaces.Unsigned_64 := Value.Valid_Until;
   begin
      Verdict := (others => <>);
      Result := Validate_Envelope (Value, Now);
      if Result.Kind /= Success then return; end if;
      for Gate in Gate_Kind loop
         Result := Check_Witness (Gate, Value.Gates (Gate), Subject, Value.Policy_Digest, Value.Checked_At, Now);
         Verdict.Gates (Gate) := Result.Kind = Success;
         if Result.Kind /= Success and then First_Failure.Kind = Success then First_Failure := Result; end if;
         if Result.Kind = Incompatible_Contract then First_Failure := Result; end if;
         Expiry := Interfaces.Unsigned_64'Min (Expiry, Value.Gates (Gate).Valid_Until);
      end loop;
      Result := First_Failure;
      if Result.Kind /= Success then return; end if;
      Verdict.Qualified := (for all Passed of Verdict.Gates => Passed);
      Verdict.Digest := To_Unbounded_String (Request_Digest (Value));
      Verdict.Valid_Until := Expiry;
   end Evaluate;

   function Encode (Value : Request) return String is separate;
   procedure Decode (Payload : String; Value : out Request; Result : out Operation_Result) is separate;
end Quality_Manager.Qualification;
