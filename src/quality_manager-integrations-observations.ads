with Quality_Manager.Integrations.Processes;
with Interfaces;

--  Classify the transport before interpreting application telemetry.
package Quality_Manager.Integrations.Observations is
   type Outcome is (Completed, Launch_Failed, Timed_Out, Cancelled, Output_Limit, Workspace_Busy,
                    Command_Failed, Missing_Measurement, Invalid_Measurement);
   type Observation is record
      Kind : Outcome := Launch_Failed;
      Peak_KiB : Interfaces.Unsigned_64 := 0;
   end record;
   function Inspect (Value : Processes.Execution_Result; Require_Peak : Boolean) return Observation;
   --  Never expose untrusted child output in the incident diagnostics.
   function Diagnostic (Value : Processes.Execution_Result; Result : Observation) return String;
end Quality_Manager.Integrations.Observations;
