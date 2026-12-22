with Quality_Manager.Candidates;
with Quality_Manager.Protection;

--  Independent native capture of complete original/candidate source; this supplies facts, never a passing gate.
package Quality_Manager.Integrations.Runner.Source_Inventories is
   --  Normalize only an explicitly configured owner SDK process, with no public model-packet decoder.
   type Report is private;
   --  Complete native capture with exact execution provenance; absent on every transport or validation refusal.

   procedure Preflight
     (Item : Adapter; Owner_Executable, Project_Path, Original_Quality_Source : String;
      Candidate : Quality_Manager.Candidates.Evidence;
      Original_Files, Candidate_Files : out Quality_Manager.Protection.Inventory;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Check the complete native export before running any candidate assessment.
   --  The result contains only inventories and cannot substitute for a post-measurement owner report.

   procedure Inspect
     (Item : Adapter; Owner_Executable, Project_Path, Original_Quality_Source : String;
      Candidate : Quality_Manager.Candidates.Evidence; Value : out Report;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Capture through the qualified native SDK executable and validate the entire closed version-one response.
   --  @param Item Trusted process environment and working directory; no runner/model operation is invoked.
   --  @param Owner_Executable Explicit operator-configured native source-inventory SDK executable.
   --  @param Project_Path Exact canonical registered project directory retained in coordinator work.
   --  @param Original_Quality_Source Original AQ identity, checked separately by the source-owner freshness adapter.
   --  @param Candidate Exact retained native execution, candidate, measurement and preliminary acceptance.
   --  @param Value Complete typed inventories and provenance, cleared on every refusal including partial input.
   --  @param Result Missing, substituted, malformed, incomplete or unsupported owner evidence fails closed.

   function Is_Present (Value : Report) return Boolean;
   --  Test whether Inspect retained one complete validated owner observation.
   --  @param Value Owner report.
   --  @return False for a default report and every failed inspection.
   function Original (Value : Report) return Quality_Manager.Protection.Inventory;
   --  Return all original native files with original AQ identity and native inventory SHA-256 in distinct roles.
   --  @param Value Present owner observation.
   --  @return Complete version-two inventory with exact executable masks.
   --  @exception Constraint_Error Report is absent.
   function Proposed (Value : Report) return Quality_Manager.Protection.Inventory;
   --  Return every native candidate file, retaining the exact candidate AQ source and AQ manifest bindings.
   --  AQ/native source correspondence and current request inputs are checked by the independent freshness adapter.
   --  @param Value Present owner observation.
   --  @return Complete version-two inventory; no native digest is relabelled as an AQ manifest.
   --  @exception Constraint_Error Report is absent.
   function Candidate_Root (Value : Report) return String;
   --  Return the native owner's resolved immutable export root for independent AQ subject correspondence checks.
   --  @param Value Present owner observation.
   --  @return Exact absolute source root supplied by the validated native SDK.
   --  @exception Constraint_Error Report is absent.
   function Native_Source_Digest (Value : Report; Original_Source : Boolean) return String;
   --  Return strong native source identities separately from opaque AQ fingerprints and the AQ manifest.
   --  @param Value Present owner observation.
   --  @param Original_Source Select the original snapshot; false selects the immutable candidate snapshot.
   --  @return Exact native-candidate-source-inventory-v1 SHA-256.
   --  @exception Constraint_Error Report is absent.
   function Identity (Value : Report) return String;
   --  Bind the complete native response, exact coordinator candidate subject and assigned original AQ identity.
   --  @param Value Present owner observation.
   --  @return Domain-separated SHA-256; it certifies no independent obligation or integration authority.
   --  @exception Constraint_Error Report is absent.
   function Payload (Value : Report) return String;
   --  Retain the complete validated owner response for immutable audit, without accepting caller-supplied JSON.
   --  @param Value Owner observation.
   --  @return Entire transport envelope, empty for an absent report.
private
   type Report is record
      Present : Boolean := False;
      Baseline, Candidate_Files : Quality_Manager.Protection.Inventory;
      Source_Root, Before_SHA256, After_SHA256, Digest, JSON : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end Quality_Manager.Integrations.Runner.Source_Inventories;
