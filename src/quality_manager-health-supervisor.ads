--  Independent Linux coordinator probe for the supervising process.
package Quality_Manager.Health.Supervisor is
   type Registration is record
      Version : Natural := 0;
      Deployment, Store_Id, Instance : Text;
      PID : Natural := 0;
   end record;
   --  Service manager registration pinned at startup outside coordinator control.
   --  @field Instance Hostkit boot and process start identity.
   type Pulse is record
      Source : Registration;
      At_Time : Seconds := 0;
   end record;
   --  The coordinator heartbeat must identify the exact registered process.
   type Finding is (Unverified, Gone, Replaced, Stalled, Responsive);
   type Observation is record
      Diagnosis : Finding := Unverified;
      Check : Reading;
      Result : Results.Operation_Result := Results.Make_Result (Results.Not_Ready);
   end record;
   --  @field Check Coordinator component of the service health snapshot.
   --  @field Result Probe validity. A valid probe can detect a failed service.

   function Inspect
     (Policy : Config.Production_Options; Expected_Store : String;
      Expected : Registration; Heartbeat : Pulse) return Observation;
   --  Check process presence and identity independently of the heartbeat.
   --  @param Policy Validated deployment and timeout.
   --  @param Expected_Store Independently pinned store.
   --  @param Expected Trusted service manager registration.
   --  @param Heartbeat Last observation, with zero time for a missing pulse.
   --  @return No signals, service activation, database writes or notifications.
end Quality_Manager.Health.Supervisor;
