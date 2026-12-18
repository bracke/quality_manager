with Quality_Manager.Storage;

--  Evaluate the independently signed decision ledger from the immutable stage chain.
package Quality_Manager.Production.Metrics is
   type Summary is record
      Projects, Remediations, Days, Scheduled_Minutes, Available_Minutes : Natural := 0;
      Decision_Digest : Text;
   end record;
   --  @field Projects Distinct eligible projects with baseline evidence.
   --  @field Remediations Unique verified outcomes with distinct execution identities.
   --  @field Days Distinct scheduled UTC days.
   --  @field Scheduled_Minutes All scheduled observation slots.
   --  @field Available_Minutes Scheduled slots with verified availability.
   --  @field Decision_Digest Exact terminal receipt including the predecessor chain.

   procedure Evaluate
     (Item : in out Storage.Store; Contract : Binding; Run, Ledger_Path, Public_Key_Path : String;
      Value : out Summary; Result : out Results.Operation_Result);
   --  Derive counts from signed production observations and enforce safety and recovery gates.
   --  Supply the independently approved binding. Only Success establishes a passing evaluation.
end Quality_Manager.Production.Metrics;
