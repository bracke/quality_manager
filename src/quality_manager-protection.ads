with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Candidates;
with Quality_Manager.Policies;
with Quality_Manager.Results;
with Quality_Manager.Storage;
with Quality_Manager.Storage.Schema;

--  Conservative protection decisions over independently captured, complete source inventories.
package Quality_Manager.Protection is
   --  Classifies exact source changes and evaluates durable operator approvals without integrating candidates.
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   --  Immutable identity or path text.
   Maximum_Files : constant := 10_000;
   --  An exhausted inventory bound refuses the decision rather than truncating evidence.

   type File_Kind is (Regular_File, Symbolic_Link, Unsupported_File);
   --  Supported source inventory entry classifications.
   --  @enum Regular_File Independently hashed regular file.
   --  @enum Symbolic_Link Unsupported indirection; never followed by this evaluator.
   --  @enum Unsupported_File Unsupported owner inventory entry.
   type File_Entry is record
      Path, SHA256 : Text;
      Size : Interfaces.Unsigned_64 := 0;
      Executable : Boolean := False;
      Kind : File_Kind := Regular_File;
      Executable_Bits : Natural := 0;
   end record;
   --  One entry in a complete, strictly sorted owner inventory.
   --  @field Path Canonical relative path with no traversal or empty components.
   --  @field SHA256 Exact lowercase SHA-256 of the file bytes.
   --  @field Size Exact byte length.
   --  @field Executable Whether any executable bit is set; version two also retains every individual bit.
   --  @field Kind Only regular files are supported in version one.
   --  @field Executable_Bits Exact octal 111 mask for version two; zero for legacy version one.
   package File_Vectors is new Ada.Containers.Vectors (Positive, File_Entry);
   --  Complete owner file inventory; omitted files must never be treated as unchanged.
   type Inventory is record
      Version : Natural := 1;
      Source_Identity, Manifest_Digest : Text;
      Files : File_Vectors.Vector;
   end record;
   --  Trusted adapter output, never a model-supplied claim of completeness.
   --  @field Version Legacy Boolean evidence is version one; exact executable masks require version two.
   --  @field Source_Identity Original AQ source for baseline, candidate AQ source for candidate.
   --  @field Manifest_Digest Independently verified owner manifest SHA-256.
   --  @field Files Entire independently captured regular-file closure, sorted by canonical path.

   type Action_Set is array (Quality_Manager.Policies.Action_Kind) of Boolean;
   --  All required permissions, including overlapping resource protections.
   type Approval_Ids is array (Quality_Manager.Policies.Action_Kind) of Text;
   --  Explicit durable operator approval for each required action; no approval search or latest selection.
   type Decision is record
      Request_Digest, Policy_Digest, Evidence_Digest : Text;
      Required : Action_Set := [others => False];
      Changed_Files : Natural := 0;
      Approved : Boolean := False;
      Checked_At, Valid_Until : Interfaces.Unsigned_64 := 0;
   end record;
   --  Inspectable decision evidence; this record is not an integration authorization.
   --  @field Request_Digest Exact candidate, baseline, inventories, plan, task and policy request binding.
   --  @field Policy_Digest Binding of both declared policy identities and every effective permission.
   --  @field Evidence_Digest Successful decision binding including exact durable approvals and validity window.
   --  @field Required Every protected action needed for the observed file changes.
   --  @field Changed_Files Number of additions, removals and byte or executable changes.
   --  @field Approved True only after all required durable approvals are validated.
   --  @field Checked_At Evaluation time; not a claim that the source remains fresh later.
   --  @field Valid_Until Earliest required approval expiry; zero when no approval is required.

   function Effective_Policy
     (Global, Project : Quality_Manager.Policies.Policy_Set) return Quality_Manager.Policies.Policy_Set;
   --  Intersect fixed maximum, global and project permissions; bind actual map contents as well as policy names.
   --  @param Global Global operator policy.
   --  @param Project Project restriction.
   --  @return Effective policy whose permissions cannot enlarge the fixed maximum.
   function Action_Name (Action : Quality_Manager.Policies.Action_Kind) return String;
   --  Name the exact protected permission for an operator approval.
   --  @param Action Required permission.
   --  @return Versioned protected-action approval name, distinct from publication authority.
   function Inventory_Digest (Value : Inventory) return String;
   --  Bind the complete inventory without inferring owner validation from its digest.
   --  @param Value Entire owner inventory including source and manifest identities.
   --  @return Domain-separated length-framed SHA-256; hashing alone does not validate completeness.
   function Validate (Value : Inventory) return Quality_Manager.Results.Operation_Result;
   --  Validate the existing bounded inventory contract for trusted owner adapters and scope inspection.
   --  This checks structure and supported evidence, while completeness remains the independent producer's duty.
   --  @param Value Complete inventory obtained independently by a trusted owner adapter.
   --  @return Existing normalized compatibility/integrity result; no source or permission authority is granted.
   procedure Assess
     (Work : Quality_Manager.Storage.Schema.Work_Item;
      Candidate : Quality_Manager.Candidates.Evidence;
      Baseline, Proposed : Inventory;
      Global, Project : Quality_Manager.Policies.Policy_Set;
      Value : out Decision;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Classify complete exact-bound evidence without granting authority or changing any state.
   --  @param Work Exact immutable work snapshot read by the trusted coordinator.
   --  @param Candidate Exact retained native and measurement provenance.
   --  @param Baseline Complete independent original source inventory.
   --  @param Proposed Complete validated immutable candidate inventory.
   --  @param Global Global operator policy.
   --  @param Project Project restriction.
   --  @param Value Review request and required actions; Approved remains false.
   --  @param Result Missing, malformed, incompatible or denied evidence fails closed.
   procedure Decide
     (Store : in out Quality_Manager.Storage.Store;
      Work_Id : String;
      Baseline, Proposed : Inventory;
      Global, Project : Quality_Manager.Policies.Policy_Set;
      Grants : Approval_Ids;
      Now : Interfaces.Unsigned_64;
      Value : out Decision;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Re-read retained work/candidate and exact durable grants, rejecting revocations and out-of-window grants.
   --  This read-only decision cannot integrate; its grants, freshness and fence must be rechecked at consumption.
   --  @param Store Coordinator evidence and operator approval store.
   --  @param Work_Id Exact owning work identity.
   --  @param Baseline Complete independent original inventory.
   --  @param Proposed Complete validated candidate inventory.
   --  @param Global Global operator policy.
   --  @param Project Project restriction.
   --  @param Grants Explicit approval identity for each required action.
   --  @param Now Trusted coordinator evaluation time.
   --  @param Value Inspectable evidence, Approved false on every failure.
   --  @param Result Normalized decision result; no source or store mutations occur.
   procedure Decide_Observed
     (Store : in out Quality_Manager.Storage.Store;
      Work_Id : String;
      Observed : Quality_Manager.Candidates.Evidence;
      Baseline, Proposed : Inventory;
      Global, Project : Quality_Manager.Policies.Policy_Set;
      Grants : Approval_Ids;
      Now : Interfaces.Unsigned_64;
      Value : out Decision;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Validate protection for an independently observed preliminary report before complete qualification persists it.
   --  The caller must obtain Observed through the trusted owner adapter. Only absent preliminary fields may be
   --  attached; every measured identity and existing conclusion must exactly preserve the retained candidate.
   --  @param Store Existing coordinator evidence and operator approvals, read without mutation.
   --  @param Work_Id Exact retained owning work identity.
   --  @param Observed Owner-authenticated candidate with optional newly observed preliminary identity and outcome.
   --  @param Baseline Complete independent original source inventory.
   --  @param Proposed Complete validated candidate inventory.
   --  @param Global Global operator policy.
   --  @param Project Project restriction.
   --  @param Grants Exact durable operator approval identities for the observed subject.
   --  @param Now Trusted evaluation time; the producer clock prevents backdated authority.
   --  @param Value Read-only decision bound to the exact observed subject, never a qualification or native permit.
   --  @param Result Substitution, replacement, stale provenance or missing approvals fails closed.
   procedure Validate_Grant
     (Stored : Quality_Manager.Storage.Stored_Entity;
      Work : Quality_Manager.Storage.Schema.Work_Item;
      Action, Content, Policy : String; Now : Interfaces.Unsigned_64;
      Expires_At : out Interfaces.Unsigned_64; Result : out Quality_Manager.Results.Operation_Result);
   --  Validate one independently read immutable approval without reopening storage or checking revocation implicitly.
   --  @param Stored Exact approved row read by the caller in its own snapshot or admission transaction.
   --  @param Work Exact immutable owning work and plan.
   --  @param Action Explicit versioned permission, distinct for protection and integration.
   --  @param Content Exact requested operation or protected-change digest.
   --  @param Policy Exact effective policy digest.
   --  @param Now Trusted current evaluation time.
   --  @param Expires_At Exclusive valid grant deadline, zero on failure.
   --  @param Result Full grant validation; the caller must also reject live revocation in its own transaction.
end Quality_Manager.Protection;
