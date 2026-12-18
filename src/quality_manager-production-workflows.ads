with Quality_Manager.Maintenance;
with Quality_Manager.Scheduler;

--  Read-only coordination across existing qualification workflows.
package Quality_Manager.Production.Workflows is
   type Action is (Hold, Refresh_Assessment, Await_Campaign, Follow_Work, Review_Evidence);
   procedure Observe
     (Database : Scheduler.Store_Access; Evidence : Maintenance.Evidence_Identity;
      Remediation, Release_Id : String; Next : out Action; Reference : out Text;
      Result : out Results.Operation_Result);
   --  Supply exactly one selector. Remediation selects campaign work and Release_Id selects a completed release.
   --  Follow existing work or resolve the verified release bundle digest.
   --  Reference holds the work id for Follow_Work and the raw SHA-256 for Review_Evidence.
   --  Neither observation grants production credit or permission to dispatch.
end Quality_Manager.Production.Workflows;
