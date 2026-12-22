with Ada.Strings.Unbounded;
with Quality_Manager.Identities;
with Quality_Manager.Integrations.Improve;
with Quality_Manager.Model;
with Quality_Manager.Results;
with Quality_Manager.Storage;

--  Creates and reconciles exact Improve remediation plans.
package Quality_Manager.Planning is
   --  Public contract for this Quality Manager unit.
   procedure Generate_Or_Reconcile
     (Store            : in out Quality_Manager.Storage.Store;
      Planner          : Quality_Manager.Integrations.Improve.Adapter;
      Project          : Quality_Manager.Identities.Project_Key;
      Assessment_Run   : Positive;
      Candidate_Source : String;
      Policy_Digest    : String;
      Workflow         : Quality_Manager.Model.Workflow_Kind;
      Stable_Id        : String;
      Result           : out Quality_Manager.Results.Operation_Result;
      Audit_Plan       : access procedure
        (Plan_Id : out Ada.Strings.Unbounded.Unbounded_String; Revision : out Positive) := null);
   --  Perform Generate Or Reconcile.
   --  @param Store Store.
   --  @param Planner Planner.
   --  @param Project Project.
   --  @param Assessment_Run Assessment Run.
   --  @param Candidate_Source Candidate Source.
   --  @param Policy_Digest Policy Digest.
   --  @param Workflow Workflow.
   --  @param Stable_Id Stable Id.
   --  @param Result Result.
   --  @param Audit_Plan Optional trusted Improve SDK generator for one documentary audit.
   --  Its saved revision is independently re-read and scoped before any coordinator work is retained.
end Quality_Manager.Planning;
