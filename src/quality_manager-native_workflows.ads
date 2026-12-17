with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Results;

--  Inspect native workflows and journal independently authorized initialization through the owning SDK.
package Quality_Manager.Native_Workflows is
   --  Independently authorized, recoverable native workflow initialization.

   type Plan is private;
   --  Immutable, exact-input initialization intent; default values grant no authority.

   procedure Prepare
     (Request_Path, Policy_Path : String; Value : out Plan;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Inspect first and prepare a native-only plan without changing the project or coordinator database.
   --  @param Request_Path Closed version-one project request.
   --  @param Policy_Path Independently selected operator policy and reviewed producer inputs.
   --  @param Value Complete immutable plan, empty on refusal.
   --  @param Result Missing evidence, partial state and incompatible contracts refuse.

   procedure Load
     (Plan_Path, Policy_Path : String; Value : out Plan;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Reload exact exported intent against current independently selected policy and source inputs.
   --  @param Plan_Path Exported version-one plan.
   --  @param Policy_Path Current independent operator policy.
   --  @param Value Validated immutable intent, empty on refusal.
   --  @param Result Modified or unsupported input refuses.

   function Ready (Value : Plan) return Boolean;
   --  Test whether the intent is complete.
   --  @param Value Intent to inspect.
   --  @return True only for a complete validated plan.
   function Fingerprint (Value : Plan) return String;
   --  Return the full content identity of validated intent.
   --  @param Value Intent to inspect.
   --  @return Full SHA-256 identity, or empty for an incomplete intent.
   function Encode (Value : Plan) return String;
   --  Export the exact immutable intent document.
   --  @param Value Intent to export.
   --  @return Exact single-line versioned JSON, or empty for an incomplete intent.

   procedure Apply
     (Value : Plan; Authorization_Path : String; Now : Interfaces.Unsigned_64;
      Result : out Quality_Manager.Results.Operation_Result;
      Cancelled : Quality_Manager.Integrations.Processes.Cancellation_Check := null);
   --  Persist intent, invoke the owning SDK and reconcile its exact operation; never execute native work.
   --  @param Value Complete immutable intent.
   --  @param Authorization_Path Independent signed initialize-only grant and signature sidecar.
   --  @param Now Trusted caller clock for grant validity and lease fencing.
   --  @param Result Existing state is preserved; interrupted intent remains recoverable without foreign adoption.
   --  @param Cancelled Cooperative bounded cancellation.

private
   type Plan is record
      Valid : Boolean := False;
      Document : Ada.Strings.Unbounded.Unbounded_String;
      Digest : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end Quality_Manager.Native_Workflows;
