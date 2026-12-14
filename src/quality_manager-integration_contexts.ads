with Ada.Strings.Unbounded;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Policies;
with Quality_Manager.Protection;
with Quality_Manager.Results;

--  Complete independently captured coordinator evidence retained before qualified native dispatch.
package Quality_Manager.Integration_Contexts is
   --  Retains complete independently captured evidence for qualified integration admission.
   Maximum_Bytes : constant := 8 * 1_024 * 1_024;
   --  Explicit complete-evidence bound; exceeding it refuses admission without truncation.
   type Context is record
      Work_Id : Ada.Strings.Unbounded.Unbounded_String;
      Native : Quality_Manager.Integration_Contracts.Binding;
      Baseline, Proposed : Quality_Manager.Protection.Inventory;
      Global_Policy, Project_Policy : Quality_Manager.Policies.Policy_Set;
      Grants : Quality_Manager.Protection.Approval_Ids;
      Integration_Approval : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   --  Only trusted owner adapters may supply this input; no CLI accepts a model's context or witness packet.
   --  @field Work_Id Exact durable work identity.
   --  @field Native Independently captured complete native execution and configured authority bindings.
   --  @field Baseline Complete independent baseline inventory.
   --  @field Proposed Complete independent sealed candidate inventory.
   --  @field Global_Policy Explicit retained global policy, including all permissions.
   --  @field Project_Policy Explicit retained project restriction, including all permissions.
   --  @field Grants Exact operator approval identities, never a latest lookup.
   --  @field Integration_Approval Separate exact integration grant; protected-resource grants do not authorize apply.
   function Encode (Value : Context) return String;
   --  Encode complete evidence for immutable coordinator retention; this grants no native authority.
   --  @param Value Trusted adapter context.
   --  @return Canonical single-line context-v1 JSON with explicit version-one or version-two inventories.
   procedure Decode
     (Payload : String; Value : out Context; Result : out Quality_Manager.Results.Operation_Result;
      Historical : Boolean := False);
   --  Decode retained evidence with exact members, duplicate rejection and explicit complete-inventory bounds.
   --  @param Payload Complete integration-context-v1 coordinator evidence.
   --  @param Value Decoded context, empty on failure.
   --  @param Result Syntax result; current qualification, grants and fencing must still be independently checked.
   --  @param Historical Explicitly read an original legacy request for recovery; never permit live legacy admission.
end Quality_Manager.Integration_Contexts;
