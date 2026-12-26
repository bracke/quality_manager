with Quality_Manager.Health;
with Quality_Manager.Identities;
with Quality_Manager.Policies;
with Quality_Manager.Storage;

--  Single-project supervised maintenance for a trusted deployment driver.
package Quality_Manager.Maintenance.Supervised is
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   Assessment_Grant_Seconds : constant Interfaces.Unsigned_64 := 600;
   --  Allow two worker deployment inspections and fresh independent observations.
   type Action is (Assess_And_Plan, Resume_Planning, Reconcile_Failure, Execute_Approved);
   type Request is record
      Failed_Run : Natural := 0;
      Attempt_Base : Natural := 0;
      --  Signed number of completed attempts before this isolated execution batch.
      Operation : Action := Assess_And_Plan;
      Project : Identities.Project_Key;
      Coordinator, Deployment_Id, Config_SHA256, Inspection, Policy_SHA256, Native_Id : Text;
      Source, Policy, Toolchain, Work_Id, Model_Id : Text;
      Revision, Work_Generation, Issued, Expires : Interfaces.Unsigned_64 := 0;
   end record;
   --  Failed_Run is mandatory only for closing a producer-confirmed terminal failure.
   --  Revision fences the onboarding record. Execution requires the exact queued work and model.
   --  Planning resumption binds a measured work identity and generation without an execution model.
   --  Source, Policy and Toolchain bind the owner assessment plan.

   function Document (Value : Request) return String;
   --  Canonical signed operation identity. Invalid or incomplete subjects have no representation.

   procedure Run
     (Value : Request; Config_Path, Evidence_Path, Grant_Path, Public_Path, Trusted_Key_SHA256 : String;
      Global : Policies.Policy_Set; Checks : Health.Snapshot; Demand : Storage.Capacity_Request;
      Alerts : in out Storage.Store; Result : out Results.Operation_Result;
      Collect : access procedure
        (Reading : out Health.Snapshot; Cost : out Storage.Capacity_Request;
         Status : out Results.Operation_Result) := null;
      Prior_Source : access function (Root, Current : String) return String := null;
      Project_Status : Boolean := False);
   --  Require independent operator trust, current onboarding, health and a capacity reservation.
   --  Project_Status repeats the signed repair inspection for the request's own project only.
   --  The driver supplies authoritative observations separately from the grant. Never integrates changes.
   --  Collect optionally supplies signed observations after deployment inspection, before opening
   --  the coordinator store. A failed collection cannot fall back to earlier samples.
end Quality_Manager.Maintenance.Supervised;
