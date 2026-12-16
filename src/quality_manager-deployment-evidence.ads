--  Supported read-only deployment environment inspection contract.
package Quality_Manager.Deployment.Evidence is
   --  Explicit operator-selected inspection inputs; no missing observation can supply its own expectation.
   procedure Inspect
     (Settings : Quality_Manager.Config.Settings; Path : String;
      Value : out Observation; Result : out Quality_Manager.Results.Operation_Result);
   --  Load strict version-one evidence and inspect without creating or migrating state.
   --  @param Settings Validated production configuration.
   --  @param Path Absolute bounded regular JSON file selected by the operator.
   --  @param Value Complete accepted observation, empty on any refusal.
   --  @param Result Normalized evidence, compatibility or inspection result.
end Quality_Manager.Deployment.Evidence;
