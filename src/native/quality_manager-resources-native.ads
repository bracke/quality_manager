with Model_Runner.Memory;

--  Typed SDK boundary compiled with the native Model Runner project.
package Quality_Manager.Resources.Native is
   procedure Observe (Root : String; Value : out Snapshot; Result : out Results.Operation_Result);
   --  @param Root Existing canonical workspace directory.
   --  @param Value Host-only observation. Missing capability data stays unknown.
   --  @param Result No admission or operational authority.

   procedure Sample
     (Root : String; Seconds : Positive; Value : out Snapshot; Result : out Results.Operation_Result);
   --  @param Root Canonical workspace.
   --  @param Seconds Configured observation interval up to one hour.
   --  @param Value Lower available memory and disk across both observations and rounded-up CPU load.
   --  @param Result No usable sample on changed processor affinity or incomplete observations.

   procedure Attach
     (Value : in out Snapshot; Expected_Id, Producer_Id : String;
      Model : Model_Runner.Memory.Plan; Session : Model_Runner.Memory.Session_Plan;
      Result : out Results.Operation_Result);
   --  @param Value Valid host-only observation. Unchanged on refusal.
   --  @param Expected_Id Expected exact model and execution settings digest.
   --  @param Producer_Id Identity supplied alongside the plans by the trusted model owner.
   --  @param Model Finalized Model Runner model plan.
   --  @param Session Finalized Model Runner session plan.
   --  @param Result Missing, inconsistent or overflowing plans cannot supply an estimate.
end Quality_Manager.Resources.Native;
