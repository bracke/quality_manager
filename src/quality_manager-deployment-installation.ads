with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Integrations.Processes;

--  Deterministic deployment bundles and independently authorized create-only installation.
package Quality_Manager.Deployment.Installation is
   --  Prepares immutable inspected plans and independently authorized create-only installation.

   type Plan is private;
   --  Complete immutable deployment intent; default and refused plans carry no authority.

   procedure Prepare
     (Config_Path, Evidence_Path, Request_Path, Policy_Path : String;
      Value : out Plan; Result : out Quality_Manager.Results.Operation_Result);
   --  Inspect and prepare a deterministic plan without mutation or service activation.
   --  @param Config_Path Explicit production configuration.
   --  @param Evidence_Path Independently reviewed deployment expectations.
   --  @param Request_Path Closed version-one installation request.
   --  @param Policy_Path Independent operator policy and trust anchor.
   --  @param Value Complete immutable plan, empty on refusal.
   --  @param Result Missing or mismatched evidence fails closed.

   procedure Load
     (Plan_Path, Policy_Path : String; Value : out Plan;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Load a bounded exported plan and revalidate the independently selected policy.
   --  @param Plan_Path Exported canonical deployment plan.
   --  @param Policy_Path Current independent operator policy.
   --  @param Value Accepted plan, empty on refusal.
   --  @param Result Unknown, modified or stale input refuses.

   function Ready (Value : Plan) return Boolean;
   --  Test whether the plan carries complete validated intent.
   --  @param Value Plan to inspect.
   --  @return True only for a complete validated intent.
   function Fingerprint (Value : Plan) return String;
   --  Return the full content identity of validated intent.
   --  @param Value Plan to inspect.
   --  @return Complete SHA-256 identity, or empty for an incomplete intent.
   function Encode (Value : Plan) return String;
   --  Export the exact immutable plan document.
   --  @param Value Plan to export.
   --  @return Canonical single-line versioned JSON, empty for an incomplete intent.

   procedure Apply
     (Value : Plan; Authorization_Path : String; Now : Interfaces.Unsigned_64;
      Result : out Quality_Manager.Results.Operation_Result;
      Cancelled : Quality_Manager.Integrations.Processes.Cancellation_Check := null);
   --  Journal and apply only the exact independently signed installation intent; never start/enable services.
   --  @param Value Complete plan with immutable input bindings.
   --  @param Authorization_Path Distinct operator-signed install-only authorization and signature sidecar.
   --  @param Now Trusted caller clock; never supplied by the authorization itself.
   --  @param Result Exact replay adopts the retained outcome; conflicts preserve unrelated state.
   --  @param Cancelled Cooperative cancellation retained for exact bounded recovery.

private
   type Plan is record
      Valid : Boolean := False;
      Document : Ada.Strings.Unbounded.Unbounded_String;
      Digest : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end Quality_Manager.Deployment.Installation;
