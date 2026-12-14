with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Results;
with Quality_Manager.Candidates;

--  Current native source-bound integration and explicitly historical request decoding grant no authority.
package Quality_Manager.Integration_Contracts is
   --  Implements the committed native wire format without issuing or inferring integration authority.
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   --  Bounded UTF-8 wire text, validated before use.
   type Binding_Field is
     (Baseline, Candidate, Coordinator_Policy, Execution_Operation, Execution_Policy, Fence, Generation,
      Integration_Operation, Invocation, Issuer, Lease_Owner, Lease_Resource, Original_Source_SHA256,
      Project, Project_Directory,
      Qualification, Qualification_SHA256, Task_Id, Task_Revision, Verifier_SHA256, Workspace, Workspace_Directory);
   --  Exact native binding members, in the producer's lexical serialization order.
   --  @enum Baseline Original native repository fingerprint.
   --  @enum Candidate Immutable native candidate SHA-256.
   --  @enum Coordinator_Policy Complete effective coordinator policy SHA-256.
   --  @enum Execution_Operation Original durable native execution operation.
   --  @enum Execution_Policy Frozen native configuration fingerprint.
   --  @enum Fence Positive canonical unsigned project lease generation.
   --  @enum Generation Positive canonical unsigned native execution generation.
   --  @enum Integration_Operation Immutable native integration operation.
   --  @enum Invocation Original ended model invocation.
   --  @enum Issuer Operator-configured independent authority identity.
   --  @enum Lease_Owner Exact durable coordinator lease owner.
   --  @enum Lease_Resource Exact project execution resource.
   --  @enum Original_Source_SHA256 Complete native original source bytes and individual executable bits.
   --  @enum Project Native project identity.
   --  @enum Project_Directory Owner-normalized absolute project path.
   --  @enum Qualification Exact independent qualification identity.
   --  @enum Qualification_SHA256 Complete independent qualification evidence digest.
   --  @enum Task_Id Original native task identity.
   --  @enum Task_Revision Original native task definition fingerprint.
   --  @enum Verifier_SHA256 Operator-pinned verifier executable digest.
   --  @enum Workspace Original isolated native workspace identity.
   --  @enum Workspace_Directory Owner-normalized absolute execution path.
   type Binding is array (Binding_Field) of Text;
   --  All 22 current native facts; historical version one omits only Original_Source_SHA256.

   function Field_Name (Field : Binding_Field) return String;
   --  Return the exact lower-case published JSON and native record member name.
   --  @param Field Published binding member.
   --  @return Case-sensitive wire name.
   function Validate
     (Value : Binding; Historical : Boolean := False) return Quality_Manager.Results.Operation_Result;
   --  Check bounded nonempty fields, digests, operations, paths and canonical positive unsigned numbers.
   --  @param Value Complete untrusted binding.
   --  @param Historical Permit the exact legacy shape for historical evidence, never live authorization.
   --  @return Syntax result only; durable independent evidence must still be checked.
   function Request_Digest (Value : Binding) return String;
   --  Reproduce native Records serialization and its two raw uint64 big-endian length frames.
   --  @param Value Current native binding or exact historical version-one binding with an absent original SHA-256.
   --  @return Native request SHA-256, with no coordinator identity-field kind bytes.
   function Canonical_Binding (Value : Binding) return String;
   --  Reproduce the original complete native record for comparison with embedded recovery provenance.
   --  @param Value Original binding; callers validate it and resolve independent retained evidence.
   --  @return Exact original version-one or current version-two native bytes, without authority or retagging.
   function Outcome_Digest (Payload : String) return String;
   --  Hash the complete public native integration outcome, excluding its CLI stdout framing newline only.
   --  @param Payload Independently validated original native outcome JSON or its exact stdout bytes.
   --  @return SHA-256 after removing at most one final LF; every other byte remains significant.
   function Matches_Candidate
     (Value : Binding; Candidate : Quality_Manager.Candidates.Evidence; Project_Path : String) return Boolean;
   --  Compare the exact retained native execution, candidate and qualification references without granting authority.
   --  @param Value Validated native request.
   --  @param Candidate Current durable independently qualified candidate.
   --  @param Project_Path Immutable owning work's canonical project path.
   --  @return Exact descriptor equality; live grants, complete evidence and fencing remain separate obligations.
   function Encode_Request (Value : Binding) return String;
   --  Encode the exact bounded native request envelope.
   --  @param Value Binding; callers validate it before use.
   --  @return Original version-one or current version-two JSON envelope including its recomputed digest.
   procedure Decode_Request
     (Payload : String; Value : out Binding; Result : out Quality_Manager.Results.Operation_Result;
      Historical : Boolean := False);
   --  Reject extra or duplicate members, unsupported versions, malformed values and substituted request digests.
   --  @param Payload Complete native authority request, at most 98,304 bytes.
   --  @param Value Complete binding on success, empty on failure.
   --  @param Result Contract and digest validation only; success does not authorize integration.
   --  @param Historical Explicitly allow historical v1 decoding; current live callers retain the default false.
   function Encode_Claim (Value : Binding) return String;
   --  Encode only the nine explicitly published claim fields for native qualified dispatch.
   --  @param Value Independently retained complete binding.
   --  @return Qualified claim; never a permit or legacy integration request.
   function Encode_Authorization
     (Value : Binding; Issued_At, Expires_At : Interfaces.Unsigned_64; Authorization_Id : String) return String;
   --  Encode the native decision after the durable authority has admitted the exact binding.
   --  @param Value Independently checked request.
   --  @param Issued_At Original trusted decision time, retained unchanged on replay.
   --  @param Expires_At Exclusive original deadline, bounded by all evidence and five minutes.
   --  @param Authorization_Id SHA-256 identity of the durable decision.
   --  @return Strict native decision; invalid intervals or identities raise Constraint_Error.
end Quality_Manager.Integration_Contracts;
