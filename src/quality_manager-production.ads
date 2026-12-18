with Ada.Strings.Unbounded;
with Quality_Manager.Results;

--  Frozen production qualification contract. No activation authority.
package Quality_Manager.Production is
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   type Repository is (Ada_Quality, Ada_Quality_Summary, Improve, Model_Runner, Quality_Manager_Owner);
   type Revisions is array (Repository) of Text;
   type Binding is record
      Sources : Revisions;
      Deployment, Policy, Verifier : Text;
   end record;
   --  @field Sources Independently pinned Git commits for all five owners.
   --  @field Deployment SHA-256 of the authorized deployment manifest.
   --  @field Policy SHA-256 of the approved policy.
   --  @field Verifier SHA-256 of the independent verification authority.

   Minimum_Projects : constant := 5;
   Minimum_Remediations : constant := 30;
   Minimum_Days : constant := 7;
   Availability_Percent : constant := 95;

   function Hex (Value : String; Width : Positive := 64) return Boolean;
   --  Accept nonzero exact-width lowercase hexadecimal identifiers.
   function Canonical (Expected : Binding) return String;
   --  Return canonical JSON bytes or an empty string on invalid binding.
   function Fingerprint (Expected : Binding) return String;
   --  SHA-256 over valid canonical bytes only.
   function Validate (Expected : Binding; Document, Digest : String) return Results.Operation_Result;
   --  Require exact approved thresholds, complete owner bindings and document digest.
end Quality_Manager.Production;
