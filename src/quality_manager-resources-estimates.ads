with Quality_Manager.Config;

--  Conservative host budgets before concurrent reservations.
package Quality_Manager.Resources.Estimates is
   type Work_Class is (Assessment, Proof, Agent);
   --  Selects the configured base memory requirement.

   type Budget is record
      Memory, Disk, CPU : Amount := 0;
   end record;
   --  @field Memory Available or required bytes.
   --  @field Disk Available or required scratch bytes.
   --  @field CPU Whole logical processors.

   type Estimate is record
      Available, Required : Budget;
      Result : Results.Operation_Result := Results.Make_Result (Results.Not_Ready);
   end record;
   --  @field Available Headroom after applying the policy floors.
   --  @field Required Cost including any model and runtime plan.
   --  @field Result Success only means that the request fits this sample.

   function Evaluate
     (Policy : Config.Production_Options; Value : Snapshot; Root, Model_Id : String;
      Now : Amount; Work : Work_Class; Scratch : Measurement; Workers : Positive) return Estimate;
   --  @param Policy Validated production options.
   --  @param Value Trusted sampled capability with plans attached for agent work.
   --  @param Root Independently expected canonical workspace.
   --  @param Model_Id Required execution digest for agent work only.
   --  @param Now UTC seconds at evaluation.
   --  @param Work Kind of work being considered.
   --  @param Scratch Upper bound for new disk usage in bytes.
   --  @param Workers Upper bound on simultaneous CPU demand.
   --  @return Unknown, stale and insufficient capacity defer without granting any lease.
end Quality_Manager.Resources.Estimates;
