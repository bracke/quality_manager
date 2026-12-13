with Ada.Strings.Unbounded;
with Quality_Manager.Policies;
with Quality_Manager.Recovery_Contracts;
with Quality_Manager.Results;

--  Trusted coordinator recovery inputs retained before invocation; no model-facing command accepts this context.
package Quality_Manager.Recovery_Contexts is
   --  Complete independently captured recovery inputs; encoding or decoding never grants mutation authority.
   Maximum_Bytes : constant := 1_048_576;
   --  Complete context bound, including the full original native request and both current policy maps.
   type Context is record
      Work_Id, Recovery_Approval : Ada.Strings.Unbounded.Unbounded_String;
      Native : Quality_Manager.Recovery_Contracts.Binding;
      Global_Policy, Project_Policy : Quality_Manager.Policies.Policy_Set;
   end record;
   --  Independently captured context; every authority check resolves its evidence from the coordinator store.
   --  @field Work_Id Exact existing remediation work identity.
   --  @field Recovery_Approval Separate exact operator recovery grant identity.
   --  @field Native Complete native recovery facts, matched against independent retained evidence before use.
   --  @field Global_Policy Explicit current global policy including all permissions.
   --  @field Project_Policy Explicit current project restrictions including all permissions.
   function Encode (Value : Context) return String;
   --  Retain complete evidence without granting authority or truncating members.
   --  @param Value Trusted owner-adapter input.
   --  @return Canonical recovery-context-v1 JSON; an exhausted context bound raises Constraint_Error.
   procedure Decode
     (Payload : String; Value : out Context; Result : out Quality_Manager.Results.Operation_Result);
   --  Decode bounded complete retained evidence; reject duplicates, extensions and unknown permissions.
   --  @param Payload Complete recovery-context-v1 JSON.
   --  @param Value Typed context on success; empty on failure.
   --  @param Result Syntax only; no failure evidence, policy, approval or lease is inferred.
end Quality_Manager.Recovery_Contexts;
