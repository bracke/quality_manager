with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Candidates;
with Quality_Manager.Results;

--  Combines independent, exact-subject gate observations without implementing any upstream verifier.
package Quality_Manager.Qualification is
   --  Requires every safety predicate and retains a separately inspectable witness for each one.
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   --  Exact identity or evidence reference.
   type Gate_Kind is (Native, Freshness, Scope, Protection, Target, Regression, Impact);
   --  The complete mandatory candidate qualification predicate.
   --  @enum Native Independent native verification, distinct from a model completion claim or export.
   --  @enum Freshness Current exact original/candidate source, task, policy and execution bindings.
   --  @enum Scope Independently checked task and candidate change scope.
   --  @enum Protection Exact protected-resource decision with every required operator grant.
   --  @enum Target Independent preliminary Improve acceptance for the exact task.
   --  @enum Regression Independent comparison against the exact compatible baseline.
   --  @enum Impact Complete required downstream qualification; unresolved impact never passes.
   type Producer_Kind is
     (No_Producer, Native_Verifier, Source_Owner, Improve_Scope, Protection_Evaluator,
      Improve_Acceptance, Quality_Comparison, Dependency_Qualifier, Coding_Model);
   --  Trusted adapter provenance, never a claim accepted directly from model output.
   --  @enum No_Producer Missing independent producer.
   --  @enum Native_Verifier Native owner's independent verification service.
   --  @enum Source_Owner Fresh source and native ownership checks through their owning services.
   --  @enum Improve_Scope Owner-authenticated task contract and candidate scope comparison.
   --  @enum Protection_Evaluator Coordinator protection evaluator over independent complete inventories.
   --  @enum Improve_Acceptance Improve's candidate-only acceptance service.
   --  @enum Quality_Comparison AQ's independent compatible assessment comparison.
   --  @enum Dependency_Qualifier Complete downstream evidence established independently of the coding model.
   --  @enum Coding_Model Untrusted completion claims; never a qualification producer.
   type Gate_State is (Missing_Evidence, Satisfied, Rejected, Unresolved);
   --  No skipped or not-applicable state can bypass a mandatory gate.
   --  @enum Missing_Evidence Independent evidence is absent.
   --  @enum Satisfied Independently established passing evidence.
   --  @enum Rejected Independently established negative evidence.
   --  @enum Unresolved Evidence exists but its obligation remains unresolved.
   type Witness is record
      Version : Natural := 1;
      Producer : Producer_Kind := No_Producer;
      State : Gate_State := Missing_Evidence;
      Subject_Digest, Policy_Digest, Evidence_Id, Evidence_Digest : Text;
      Observed_At, Valid_Until : Interfaces.Unsigned_64 := 0;
   end record;
   --  Trusted owner-adapter normalization, not an externally accepted assertion or integration capability.
   --  @field Version Supported coordinator witness contract, exactly one; owner adapters validate owner schemas.
   --  @field Producer Actual independent source of the validated observation.
   --  @field State Explicit normalized result; missing and unresolved never count as satisfied.
   --  @field Subject_Digest Exact Candidates.Qualification_Binding shared by all seven gates.
   --  @field Policy_Digest Exact effective protection and qualification policy.
   --  @field Evidence_Id Independently resolvable immutable owner evidence reference.
   --  @field Evidence_Digest SHA-256 binding of the complete validated owner evidence.
   --  @field Observed_At Trusted observation time; future observations are invalid.
   --  @field Valid_Until Exclusive bounded validity; an absent or expired validity never passes.
   type Witness_Set is array (Gate_Kind) of Witness;
   --  One distinct, inspectable obligation per mandatory gate.
   type Request is record
      Version : Natural := 1;
      Candidate : Quality_Manager.Candidates.Evidence;
      Policy_Digest, Lease_Resource, Lease_Owner : Text;
      Lease_Generation, Checked_At, Valid_Until : Interfaces.Unsigned_64 := 0;
      Gates : Witness_Set;
   end record;
   --  Frozen coordinator qualification input; lease authority is rechecked by the durable consumer.
   --  @field Version Supported complete predicate contract, exactly one.
   --  @field Candidate Exact ended execution, immutable request, completed assessment and preliminary conclusion.
   --  @field Policy_Digest Exact effective qualification policy.
   --  @field Lease_Resource Exact project lease resource expected at persistence and consumption.
   --  @field Lease_Owner Exact coordinator owner.
   --  @field Lease_Generation Positive fencing generation.
   --  @field Checked_At Trusted evaluation time, never inferred from an arbitrary caller's claimed past.
   --  @field Valid_Until Exclusive finite envelope limit; derived decision validity is also bounded by every witness.
   --  @field Gates Complete independent observations; no gate is inferred from another gate's success.
   type Gate_Decisions is array (Gate_Kind) of Boolean;
   --  Inspectable derived results; defaults never qualify a candidate.
   type Decision is record
      Gates : Gate_Decisions := [others => False];
      Qualified : Boolean := False;
      Digest : Text;
      Valid_Until : Interfaces.Unsigned_64 := 0;
   end record;
   --  Derived evidence only; this record grants no native integration authority.
   --  @field Gates Independently checked gate results.
   --  @field Qualified True only when the complete conjunction passes.
   --  @field Digest Domain-separated binding of the entire accepted request, absent on every failure.
   --  @field Valid_Until Earliest accepted envelope or witness expiry, zero on failure.
   function Expected_Producer (Gate : Gate_Kind) return Producer_Kind;
   --  Return the independent service permitted to supply one mandatory obligation.
   --  @param Gate Candidate predicate.
   --  @return Sole permitted normalized producer; coding-model claims are never permitted.
   function Policy_Binding (Effective_Policy : String) return String;
   --  Bind the coordinator's opaque frozen policy identity without assuming an upstream fingerprint algorithm.
   --  @param Effective_Policy Exact effective policy retained in the immutable work payload.
   --  @return Domain-separated SHA-256 used by every normalized qualification witness.
   function Policy_Binding (Quality_Policy, Protection_Policy : String) return String;
   --  Bind the upstream quality policy and independently frozen coordinator permission map as distinct domains.
   --  @param Quality_Policy Exact upstream policy fingerprint retained in work and Improve provenance.
   --  @param Protection_Policy Exact coordinator permission-map digest; empty only for retained legacy contracts.
   --  @return Complete policy binding; the empty legacy case preserves its original one-policy digest.
   function Witness_Digest (Gate : Gate_Kind; Value : Witness) return String;
   --  Bind the predicate identity and every normalized evidence field.
   --  @param Gate Exact obligation.
   --  @param Value Complete validated observation.
   --  @return Length-framed SHA-256; a digest alone does not establish producer independence.
   function Request_Digest (Value : Request) return String;
   --  Bind all seven witnesses, candidate provenance, policy, fence and bounded validity.
   --  @param Value Complete request.
   --  @return Deterministic length-framed SHA-256; not a claim that the request qualifies.
   function Check_Witness
     (Gate : Gate_Kind; Value : Witness; Subject, Policy : Text;
      Checked_At, Now : Interfaces.Unsigned_64) return Quality_Manager.Results.Operation_Result;
   --  Check one owner observation without granting qualification. Negative_Result means a verified rejection.

   procedure Evaluate
     (Value : Request;
      Now : Interfaces.Unsigned_64;
      Verdict : out Decision;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Require Native AND Freshness AND Scope AND Protection AND Target AND Regression AND Impact.
   --  @param Value Trusted owner-adapter observations; no model-supplied witness packet is accepted by a CLI.
   --  @param Now Trusted current evaluation time; persistence and consumption also check their producer clock.
   --  @param Verdict Derived conjunction and immutable evidence identity, never an integration capability.
   --  @param Result Missing, negative, unresolved, unsupported, stale and substituted evidence fail explicitly.
   function Encode (Value : Request) return String;
   --  Encode the complete predicate and each independent witness as an inspectable version-one envelope.
   --  @param Value Complete normalized request.
   --  @return Canonical JSON; encoding grants no qualification authority.
   procedure Decode (Payload : String; Value : out Request; Result : out Quality_Manager.Results.Operation_Result);
   --  Decode bounded complete evidence without accepting extra fields, duplicate keys or unknown states.
   --  @param Payload Complete candidate-qualification-v1 envelope.
   --  @param Value Decoded request, empty on failure; Evaluate remains mandatory after decoding.
   --  @param Result Normalized syntax or compatibility result, never a qualification decision.
end Quality_Manager.Qualification;
