--  Supported read-only deployment environment inspection contract.
package Quality_Manager.Deployment.Evidence is
   --  Explicit operator-selected inspection inputs; no missing observation can supply its own expectation.
   procedure Inspect
     (Settings : Quality_Manager.Config.Settings; Path : String;
      Value : out Observation; Result : out Quality_Manager.Results.Operation_Result;
      Wait_For_Quality : Boolean := True; Status_Project : Natural := 0);
   --  Load strict version-one evidence and inspect without creating or migrating state.
   --  @param Status_Project Probe this project's Improve status for a repair, or zero for portfolio inspection.
   --  @param Wait_For_Quality Allow the quality identity probe to wait for a database writer.
   --  @param Settings Validated production configuration.
   --  @param Path Absolute bounded regular JSON file selected by the operator.
   --  @param Value Complete accepted observation, empty on any refusal.
   --  @param Result Normalized evidence, compatibility or inspection result.
end Quality_Manager.Deployment.Evidence;
