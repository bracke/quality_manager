with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Config;
with Quality_Manager.Results;

--  Evaluate current service evidence before scheduling any autonomous work.
package Quality_Manager.Health is
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   subtype Seconds is Interfaces.Unsigned_64;
   type Component is (Coordinator, State_Integrity, Assessment, Model, Backup, Local_Inbox, Capacity);
   --  Independently observed dependencies of the coordinator.
   type Condition is (Unknown, Available, Failed);
   --  Unknown is never positive evidence.
   type Reading is record
      State : Condition := Unknown;
      Observed : Seconds := 0;
      Evidence : Text;
   end record;
   --  @field State Explicit result of the trusted component check.
   --  @field Observed UTC second of the observation.
   --  @field Evidence SHA-256 reference to the original observation.
   type Readings is array (Component) of Reading;
   type Snapshot is record
      Version : Natural := 0;
      Deployment, Store_Id : Text;
      Checks : Readings;
   end record;
   --  One deployment and coordinator identity for the complete observation set.

   type Level is (Unavailable, Unsafe, Degraded, Healthy);
   type Fault_Set is array (Component) of Boolean;
   type Report is record
      Status : Level := Unavailable;
      Faults : Fault_Set := [others => True];
      Independent_Assessment, Mutation : Boolean := False;
      Result : Results.Operation_Result := Results.Make_Result (Results.Not_Ready);
   end record;
   --  @field Status Highest priority health condition.
   --  @field Faults Every failed, unknown or stale observation.
   --  @field Independent_Assessment Only read-only checks outside any untrusted coordinator state.
   --  @field Mutation Health prerequisite only. All other permissions and leases remain mandatory.
   --  @field Result Contract validation result, independent of service health.

   function Evaluate
     (Policy : Config.Production_Options; Expected_Store : String; Now : Seconds;
      Value : Snapshot) return Report;
   --  @param Policy Validated deployment and freshness settings.
   --  @param Expected_Store Independently observed coordinator identity.
   --  @param Now UTC evaluation time.
   --  @param Value Trusted owner observations.
   --  @return Missing or conflicting evidence cannot enable work.
end Quality_Manager.Health;
