with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Model;
with Quality_Manager.Results;

--  Exact coordinator-owned references to immutable candidate evidence; upstream producers own the evidence itself.
package Quality_Manager.Candidates is
   --  Retain exact candidate references while independent upstream producers own the evidence and qualification.
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   --  Bounded, validated identity text.

   type Native_Identity is record
      Project_Id, Task_Id, Task_Revision, Operation_Id, Source_Fingerprint, Execution_Policy : Text;
      Generation : Interfaces.Unsigned_64 := 0;
      Workspace_Id, Invocation_Id : Text;
   end record;
   --  Exact native execution expected by the coordinator.
   --  @field Project_Id Native project identity.
   --  @field Task_Id Published native task.
   --  @field Task_Revision Exact native definition revision.
   --  @field Operation_Id Durable native execution operation.
   --  @field Source_Fingerprint Original native source binding.
   --  @field Execution_Policy Frozen native execution policy.
   --  @field Generation Exact positive ended execution generation.
   --  @field Workspace_Id Owned native workspace.
   --  @field Invocation_Id Ended native model invocation.

   type Evidence is record
      Version : Natural := 1;
      Work_Id, Work_Digest : Text;
      Native : Native_Identity;
      Candidate_Id, Manifest_Digest, Request_Digest, Candidate_Source : Text;
      Assessment_Run : Natural := 0;
      Preliminary_Report : Text;
      Target_Satisfied : Boolean := False;
      Qualification_Digest, Integration_Operation, Integrated_Native_Source, Final_Verification : Text;
   end record;
   --  Versioned references retained atomically with lifecycle transitions.
   --  @field Version Supported reference encoding, exactly one.
   --  @field Work_Id Owning durable work identity.
   --  @field Work_Digest SHA-256 binding of the complete immutable stored work payload.
   --  @field Native Exact native execution ownership.
   --  @field Candidate_Id Immutable native candidate SHA-256.
   --  @field Manifest_Digest AQ candidate manifest SHA-256.
   --  @field Request_Digest Original immutable AQ request SHA-256.
   --  @field Candidate_Source AQ candidate source fingerprint.
   --  @field Assessment_Run Exact completed candidate assessment, absent until completion.
   --  @field Preliminary_Report Exact preliminary Improve report identity.
   --  @field Target_Satisfied Independent preliminary acceptance result; absence is false.
   --  @field Qualification_Digest Reference to a separate independently established qualification receipt.
   --  @field Integration_Operation Exact journaled integration operation, absent before integration.
   --  @field Integrated_Native_Source Exact native repository fingerprint reported after integration.
   --  @field Final_Verification Exact registered-source verification evidence after integration.

   function Work_Digest (Payload : String) return String;
   --  Bind the complete stored project, plan, policy and work provenance without inferring any latest identity.
   --  @param Payload Original immutable stored work payload.
   --  @return Domain-separated length-framed SHA-256.
   function Subject_Digest (Value : Evidence) return String;
   --  Bind the exact work and native execution independently of later progress.
   --  @param Value Candidate references.
   --  @return Domain-separated length-framed SHA-256.
   function Qualification_Binding (Value : Evidence) return String;
   --  Bind the subject, completed measurement and preliminary acceptance expected by a qualification receipt.
   --  @param Value Completed preliminary references.
   --  @return Exact qualification subject SHA-256; this function grants no qualification authority.
   function Validate (Value : Evidence; Stage : Quality_Manager.Model.Work_State)
      return Quality_Manager.Results.Operation_Result;
   --  Reject unsupported contracts and missing stage-specific evidence.
   --  @param Value Exact candidate references.
   --  @param Stage Requested lifecycle state.
   --  @return Normalized contract, evidence or success result; success here does not authorize integration.
   function Preserves (Previous, Following : Evidence) return Boolean;
   --  Check immutable subject and all previously established evidence bindings.
   --  @param Previous Previously persisted references.
   --  @param Following Proposed progress for the same subject.
   --  @return True only when established evidence is unchanged.
   function Encode (Value : Evidence) return String;
   --  Encode the complete versioned reference record with unambiguous JSON string escaping.
   --  @param Value Candidate references.
   --  @return Complete bounded schema-1 reference record.
   procedure Decode (Payload : String; Value : out Evidence; Result : out Quality_Manager.Results.Operation_Result);
   --  Decode without accepting unknown versions, duplicate keys, extra members or unbounded values.
   --  @param Payload Complete persisted reference record.
   --  @param Value Decoded references, empty on failure.
   --  @param Result Normalized decode result.
end Quality_Manager.Candidates;
