with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Results;

--  The committed native recovery wire domain; parsing or encoding never authorizes source writes.
package Quality_Manager.Recovery_Contracts is
   --  Strict native recovery wire facts, separate from independent evidence and live authorization.
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   --  Complete UTF-8 bytes retained without normalization or truncation.
   Maximum_Request_Bytes : constant := 524_288;
   --  Published complete recovery envelope bound.
   Maximum_Record_Bytes : constant := 262_144;
   --  Published complete canonical native record bound.

   type Binding_Field is
     (Configuration, Coordinator_Policy, Execution_Operation, Failure_Id, Failure_SHA256, Fence, Generation,
      Integrated_Source, Integration_Operation, Integration_Outcome_SHA256, Integration_Request,
      Integration_Request_SHA256, Invocation, Issuer, Lease_Owner, Lease_Resource, Preimage_SHA256, Project,
      Project_Directory, Recovery_Operation, Task_Id, Task_Revision, Verifier_SHA256, Workspace);
   --  Exact lexical order of the 24 published native binding members.
   --  @enum Configuration Current native configuration fingerprint.
   --  @enum Coordinator_Policy Current independently retained coordinator policy SHA-256.
   --  @enum Execution_Operation Original native execution.
   --  @enum Failure_Id Exact failed post-integration verification reference.
   --  @enum Failure_SHA256 Complete independently resolved failure evidence digest.
   --  @enum Fence Current positive canonical unsigned recovery lease generation.
   --  @enum Generation Original positive canonical unsigned native execution generation.
   --  @enum Integrated_Source Immutable source identity observed by the original integration.
   --  @enum Integration_Operation Original native integration.
   --  @enum Integration_Outcome_SHA256 Exact original public integration outcome digest.
   --  @enum Integration_Request Complete canonical original 21-member native request, including line breaks.
   --  @enum Integration_Request_SHA256 Original integration-domain length-framed request digest.
   --  @enum Invocation Original ended invocation.
   --  @enum Issuer Current operator-pinned independent authority.
   --  @enum Lease_Owner Current recovery lease owner.
   --  @enum Lease_Resource Exact project recovery resource.
   --  @enum Preimage_SHA256 Immutable native original-file descriptor identity.
   --  @enum Project Native project identity.
   --  @enum Project_Directory Original canonical absolute project directory.
   --  @enum Recovery_Operation Distinct durable recovery operation.
   --  @enum Task_Id Original native task.
   --  @enum Task_Revision Original native task definition fingerprint.
   --  @enum Verifier_SHA256 Current pinned verifier executable digest.
   --  @enum Workspace Original ended workspace.
   type Binding is array (Binding_Field) of Text;
   --  Untrusted native facts; independent durable evidence and live authority remain mandatory.

   function Field_Name (Field : Binding_Field) return String;
   --  Return the exact lower-case published member name.
   --  @param Field Published binding member.
   --  @return Case-sensitive native JSON and record name.
   function Validate (Value : Binding) return Quality_Manager.Results.Operation_Result;
   --  Validate complete bounded syntax, distinct operations and both native request digest domains.
   --  The embedded original remains untrusted until Matches_Integration succeeds against retained owner context.
   --  @param Value Complete untrusted recovery facts.
   --  @return Syntax result only; no failure evidence, grant, policy or lease is inferred.
   function Canonical_Binding (Value : Binding) return String;
   --  Reproduce the complete native recovery record for hashing and immutable retention.
   --  @param Value Binding; callers validate it before use.
   --  @return Version-one record bytes; an exhausted complete-record bound raises Constraint_Error.
   function Request_Digest (Value : Binding) return String;
   --  Apply the two native unsigned 64-bit big-endian byte-length frames in the recovery domain.
   --  @param Value Complete native binding.
   --  @return SHA-256 of domain and canonical record, never an integration-domain digest.
   function Matches_Integration
     (Value : Binding; Original : Quality_Manager.Integration_Contracts.Binding) return Boolean;
   --  Compare the exact embedded original and shared native facts with independently retained A14 context.
   --  @param Value Untrusted recovery request.
   --  @param Original Independently resolved original integration binding.
   --  @return Exact original provenance equality; actual failure, separate grant and current authority are separate.
   function Encode_Request (Value : Binding) return String;
   --  Encode exactly four envelope members without truncation.
   --  @param Value Binding; callers validate it before dispatch.
   --  @return Native request JSON; exhausted complete-envelope bounds raise Constraint_Error.
   procedure Decode_Request
     (Payload : String; Value : out Binding; Result : out Quality_Manager.Results.Operation_Result);
   --  Reject extra/duplicate members, unsupported versions, malformed values and substituted request digests.
   --  @param Payload Complete native authority request within Maximum_Request_Bytes.
   --  @param Value Complete syntax-checked binding on success, empty on failure.
   --  @param Result No decoded field grants authority or replaces independent evidence resolution.
   function Encode_Claim (Value : Binding) return String;
   --  Encode the exact 12-member caller claim from retained coordinator facts.
   --  @param Value Complete validated binding.
   --  @return Claim JSON, never an opaque native mutation permit.
   function Encode_Authorization
     (Value : Binding; Issued_At, Expires_At : Interfaces.Unsigned_64; Authorization_Id : String) return String;
   --  Encode the strict decision only after independent durable admission.
   --  @param Value Independently resolved complete request.
   --  @param Issued_At Original positive trusted UTC Unix time.
   --  @param Expires_At Exclusive unchanged deadline, at most 300 seconds after issuance.
   --  @param Authorization_Id SHA-256 identity of the durable independent decision.
   --  @return Eight-member native reply; invalid intervals or identities raise Constraint_Error.
end Quality_Manager.Recovery_Contracts;
