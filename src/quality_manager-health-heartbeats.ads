with Quality_Manager.Health.Supervisor;

--  Process-specific progress markers. Only an external observer can assess them.
package Quality_Manager.Health.Heartbeats is
   procedure Publish
     (Directory, Invocation, Deployment, Store, Pin : String; Result : out Results.Operation_Result);
   --  Atomically publish one checkpoint after inspecting the deployment.

   function Observe
     (Directory, Invocation, Pin, Store : String; Policy : Config.Production_Options;
      Expected : Supervisor.Registration) return Supervisor.Observation;
   --  Expected must come from the service manager independently of the checkpoint.
end Quality_Manager.Health.Heartbeats;
