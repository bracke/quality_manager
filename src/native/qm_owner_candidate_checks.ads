with Ada.Strings.Unbounded;
with Ada_Quality.Policy;
with Improve.Config;
with Quality_Manager.Integrations.Runner.Source_Inventories;
with Quality_Manager.Qualification;
with Quality_Manager.Results;
with Quality_Manager.Candidates;

--  Optional typed adapter over authenticated coordinator work and the existing independent owner APIs.
package QM_Owner_Candidate_Checks is
   --  Observe freshness, task scope, preliminary acceptance and regression without granting integration.
   type Report is private;
   --  Only Inspect can populate the four owner observations; Native, Protection and Impact remain independent.

   procedure Inspect
     (Coordinator_Path, Work_Id, State_Path, Quality_Path, Native_Runner, Inventory_Executable : String;
      Inherited_Policy : Ada_Quality.Policy.Quality_Policy; Settings : Improve.Config.Settings;
      Value : out Report; Result : out Quality_Manager.Results.Operation_Result);
   --  Read exact retained work/candidate bindings and resolve every supplied observation through its actual owner.
   --  @param Coordinator_Path Existing coordinator database, opened read-only without migration or state creation.
   --  @param Work_Id Exact retained work identity; neither latest work nor a caller-supplied work packet is accepted.
   --  @param State_Path Existing Improve database containing the exact originating revision and publication.
   --  @param Quality_Path Existing AQ database retaining the exact baseline and completed candidate request.
   --  @param Native_Runner Explicit qualified native candidate CLI required by the owner acceptance use case.
   --  @param Inventory_Executable Explicit qualified native inventory SDK executable.
   --  @param Inherited_Policy Trusted registered effective quality policy originally used for measurement.
   --  @param Settings Trusted Improve policy and bounded evidence limits.
   --  @param Value Private owner observations, entirely absent on a missing or mismatched prerequisite.
   --  @param Result Normalized owner or evidence failure; no source, database or native integration is performed.

   function Is_Present (Value : Report) return Boolean;
   --  Test whether all four owner observations were independently resolved for the same retained subject.
   --  @param Value Owner report.
   --  @return Presence, not a complete qualification decision.
   function Witness_Of
     (Value : Report; Gate : Quality_Manager.Qualification.Gate_Kind)
      return Quality_Manager.Qualification.Witness;
   --  Return one independently established observation without inferring any other safety predicate.
   --  @param Value Owner report.
   --  @param Gate Requested exact obligation.
   --  @return Freshness, Scope, Target or Regression evidence; missing for absent reports and all other gates.
   function Inventories (Value : Report)
      return Quality_Manager.Integrations.Runner.Source_Inventories.Report;
   --  Return the actual native capture for the separate protection evaluator and later source rechecks.
   --  @param Value Present owner report.
   --  @return Private independently captured native source inventories.
   --  @exception Constraint_Error Report is absent.
   function Candidate_Of (Value : Report) return Quality_Manager.Candidates.Evidence;
   --  Return retained immutable provenance with only the actual owner preliminary identity and outcome attached.
   --  Record_Qualification checks that these references preserve the retained measured candidate. Its receipt
   --  then permits the existing fenced lifecycle to persist preliminary references with the qualified transition.
   --  @param Value Present owner report.
   --  @return Exact measured candidate plus independently observed preliminary references.
   --  @exception Constraint_Error Report is absent.
   function Payload (Value : Report) return String;
   --  Retain complete owner identities and conclusions for immutable audit; no raw decoder is exposed.
   --  @param Value Owner report.
   --  @return Complete evidence envelope, empty for an absent report.
private
   type Report is record
      Present : Boolean := False;
      Gates : Quality_Manager.Qualification.Witness_Set;
      Source : Quality_Manager.Integrations.Runner.Source_Inventories.Report;
      Candidate : Quality_Manager.Candidates.Evidence;
      JSON : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end QM_Owner_Candidate_Checks;
