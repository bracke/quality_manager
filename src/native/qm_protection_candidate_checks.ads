with Ada.Strings.Unbounded;
with QM_Owner_Candidate_Checks;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Policies;
with Quality_Manager.Protection;
with Quality_Manager.Qualification;
with Quality_Manager.Results;

--  Protection evidence over private owner observations and exact durable operator approvals.
package QM_Protection_Candidate_Checks is
   --  Independently normalize protection evidence from authenticated owner reports and durable approvals.
   type Report is private;
   --  Only Inspect can establish this observation; no raw witness or inventory decoder is exposed.
   procedure Inspect
     (Coordinator_Path : String; Owners : QM_Owner_Candidate_Checks.Report;
      Runner : Quality_Manager.Integrations.Runner.Adapter; Inventory_Executable : String;
      Global, Project : Quality_Manager.Policies.Policy_Set; Grants : Quality_Manager.Protection.Approval_Ids;
      Value : out Report; Result : out Quality_Manager.Results.Operation_Result);
   --  Resolve exact retained work and grants; recheck complete native source before and after the decision.
   --  @param Coordinator_Path Existing coordinator database, opened read-only without migration or creation.
   --  @param Owners Present private owner observations for the same retained measured candidate.
   --  @param Runner Trusted native process configuration used only for the read-only source SDK.
   --  @param Inventory_Executable Explicit qualified native source inventory executable.
   --  @param Global Frozen global operator policy.
   --  @param Project Frozen project restriction, never an expansion of global authority.
   --  @param Grants Exact durable operator approval identities, without searches or implicit approvals.
   --  @param Value Private protection observation, absent on every refusal.
   --  @param Result No qualification, integration or authoritative task completion is performed.
   function Is_Present (Value : Report) return Boolean;
   --  Test whether all source, subject, policy and permission checks succeeded.
   --  @param Value Private report.
   --  @return Presence of a protection observation only.
   function Witness_Of (Value : Report) return Quality_Manager.Qualification.Witness;
   --  Return only the independently evaluated Protection obligation.
   --  @param Value Private report.
   --  @return Exact finite observation, or a missing witness for an absent report.
   function Decision_Of (Value : Report) return Quality_Manager.Protection.Decision;
   --  Inspect the actual permission decision without granting native authority.
   --  @param Value Present report.
   --  @return Exact observed subject and validated durable approval binding.
   --  @exception Constraint_Error Report is absent.
   function Payload (Value : Report) return String;
   --  Retain complete owner observations, normalized protection evidence and exact approval references for audit.
   --  @param Value Private report.
   --  @return Complete bounded JSON, empty for an absent report; no evidence is truncated.
private
   type Report is record
      Present : Boolean := False;
      Protected_Decision : Quality_Manager.Protection.Decision;
      Witness : Quality_Manager.Qualification.Witness;
      JSON : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end QM_Protection_Candidate_Checks;
