with Quality_Manager.Candidates;
with Quality_Manager.Qualification;

--  Resolve independent native workspace checks through an explicitly configured owner SDK adapter.
package Quality_Manager.Integrations.Runner.Candidate_Checks is
   --  Coordinate trusted native inspection without creating integration or registered-source authority.
   type Report is private;
   --  Only Inspect can construct a usable report; no model-supplied receipt decoder is exposed.

   procedure Inspect
     (Item : Adapter; Project_Path : String; Candidate : Quality_Manager.Candidates.Evidence;
      Verification_Id, Policy_Digest : String; Value : out Report;
      Result : out Quality_Manager.Results.Operation_Result; Valid_For_Seconds : Positive := 120);
   --  Re-read one exact candidate, verification and ended native operation, without granting integration.
   --  @param Item Adapter with a trusted operator-configured candidate evidence executable.
   --  @param Project_Path Exact registered native project directory.
   --  @param Candidate Completed candidate assessment and exact native execution references.
   --  @param Verification_Id Explicit native verification identity; never selects an older or latest pass.
   --  @param Policy_Digest Frozen coordinator qualification policy SHA-256.
   --  @param Value Private report, empty on every refusal.
   --  @param Result Missing, substituted, failed or unsupported owner evidence fails closed.
   --  @param Valid_For_Seconds Finite observation window, at most 300 seconds, bounded by the producer clock.

   function Payload (Value : Report) return String;
   --  Return complete validated owner evidence for immutable retention by the coordinator.
   --  @param Value Report returned by Inspect.
   --  @return Complete transport envelope, empty for an absent report.

   function Witness_Of (Value : Report) return Quality_Manager.Qualification.Witness;
   --  Normalize only the Native obligation; all six other obligations remain independent.
   --  @param Value Report returned by Inspect.
   --  @return Exact subject/policy/evidence/time binding, or a missing witness for an absent report.

private
   type Report is record
      JSON : Ada.Strings.Unbounded.Unbounded_String;
      Native : Quality_Manager.Qualification.Witness;
   end record;
end Quality_Manager.Integrations.Runner.Candidate_Checks;
