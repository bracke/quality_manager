with Ada.Strings.Fixed;
with Quality_Manager.Identities;

package body Quality_Manager.Candidates is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Identities;
   use Quality_Manager.Model;
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;

   function SHA256 (Value : Text) return Boolean is
      Image : constant String := To_String (Value);
   begin
      return Image'Length = 64 and then (for all Byte of Image => Byte in '0' .. '9' | 'a' .. 'f');
   end SHA256;

   function Present (Value : Text) return Boolean is
      Image : constant String := To_String (Value);
   begin
      return Image'Length in 1 .. 1_024 and then
        (for all Byte of Image => Byte >= ' ' and then Byte /= ASCII.DEL);
   end Present;

   function Work_Digest (Payload : String) return String is
     (Canonical_Digest ([Text_Value ("qm-candidate-work-v1"), Text_Value (Payload)]));

   function Subject_Digest (Value : Evidence) return String is
     (Canonical_Digest
        ([Text_Value ("qm-candidate-subject-v1"), Text_Value (To_String (Value.Work_Id)),
          Text_Value (To_String (Value.Work_Digest)), Text_Value (To_String (Value.Native.Project_Id)),
          Text_Value (To_String (Value.Native.Task_Id)), Text_Value (To_String (Value.Native.Task_Revision)),
          Text_Value (To_String (Value.Native.Operation_Id)), Text_Value (To_String (Value.Native.Source_Fingerprint)),
          Text_Value (To_String (Value.Native.Execution_Policy)), Number_Value (Value.Native.Generation),
          Text_Value (To_String (Value.Native.Workspace_Id)), Text_Value (To_String (Value.Native.Invocation_Id))]));

   function Qualification_Binding (Value : Evidence) return String is
     (Canonical_Digest
        ([Text_Value ("qm-candidate-qualification-binding-v1"), Text_Value (Subject_Digest (Value)),
          Text_Value (To_String (Value.Candidate_Id)), Text_Value (To_String (Value.Manifest_Digest)),
          Text_Value (To_String (Value.Request_Digest)), Text_Value (To_String (Value.Candidate_Source)),
          Number_Value (Interfaces.Unsigned_64 (Value.Assessment_Run)),
          Text_Value (To_String (Value.Preliminary_Report)), Text_Value (Value.Target_Satisfied'Image)]));

   function Native_Present (Value : Native_Identity) return Boolean is
     (Present (Value.Project_Id) and then Present (Value.Task_Id) and then Present (Value.Task_Revision)
      and then Present (Value.Operation_Id) and then Present (Value.Source_Fingerprint)
      and then Present (Value.Execution_Policy) and then Value.Generation > 0
      and then Present (Value.Workspace_Id) and then Present (Value.Invocation_Id));

   function Preliminary_Present (Value : Text) return Boolean is
      Image : constant String := To_String (Value);
      Prefix : constant String := "preliminary-candidate-sha256-v1:";
   begin
      return Image'Length = Prefix'Length + 64 and then
        Image (Image'First .. Image'First + Prefix'Length - 1) = Prefix and then
        SHA256 (To_Unbounded_String (Image (Image'First + Prefix'Length .. Image'Last)));
   end Preliminary_Present;

   function Optional_Digest (Value : Text) return Boolean is (Length (Value) = 0 or else SHA256 (Value));
   function Optional_Text (Value : Text) return Boolean is (Length (Value) = 0 or else Present (Value));

   function Malformed_References (Value : Evidence) return Boolean is
     (not Optional_Digest (Value.Candidate_Id)
        or else not Optional_Digest (Value.Manifest_Digest)
        or else not Optional_Digest (Value.Request_Digest)
        or else not Optional_Digest (Value.Qualification_Digest)
        or else (Length (Value.Preliminary_Report) > 0 and then not Preliminary_Present (Value.Preliminary_Report))
        or else not Optional_Text (Value.Candidate_Source)
        or else not Optional_Text (Value.Integration_Operation)
        or else not Optional_Text (Value.Integrated_Native_Source)
        or else not Optional_Text (Value.Final_Verification)
        or else (Value.Target_Satisfied and then Length (Value.Preliminary_Report) = 0));

   function Validate_Core (Value : Evidence) return Operation_Result is
   begin
      if Value.Version /= 1 then
         return Make_Result (Incompatible_Contract, "unsupported candidate reference contract", "qm.candidate.version");
      elsif Malformed_References (Value)
      then
         return Make_Result (Integrity_Error, "malformed candidate evidence reference", "qm.candidate.reference");
      elsif not Present (Value.Work_Id) or else not SHA256 (Value.Work_Digest)
        or else not Native_Present (Value.Native)
      then
         return Make_Result (Not_Ready, "exact candidate execution provenance is missing", "qm.candidate.native");
      end if;
      return Make_Result (Success);
   end Validate_Core;

   function Subject_Present (Value : Evidence) return Boolean is
     (SHA256 (Value.Candidate_Id) and then SHA256 (Value.Manifest_Digest)
      and then SHA256 (Value.Request_Digest) and then Present (Value.Candidate_Source));

   function Qualification_Present (Value : Evidence) return Boolean is
     (Preliminary_Present (Value.Preliminary_Report) and then Value.Target_Satisfied
      and then SHA256 (Value.Qualification_Digest));

   function Validate (Value : Evidence; Stage : Work_State) return Operation_Result is
      Subject_Required : constant Boolean := Stage in Candidate_Assessing | Candidate_Verifying |
        Candidate_Qualified | Awaiting_Integration | Awaiting_Assessment | Verifying | Verified | Integration_Recovery;
      Measurement_Required : constant Boolean := Stage in Candidate_Verifying | Candidate_Qualified |
        Awaiting_Integration | Awaiting_Assessment | Verifying | Verified | Integration_Recovery;
      Qualification_Required : constant Boolean := Stage in Candidate_Qualified | Awaiting_Integration |
        Awaiting_Assessment | Verifying | Verified | Integration_Recovery;
      Core : constant Operation_Result := Validate_Core (Value);
   begin
      if Core.Kind /= Success then return Core; end if;
      if Subject_Required and then not Subject_Present (Value) then
         return Make_Result (Not_Ready, "immutable candidate request bindings are missing", "qm.candidate.subject");
      elsif Measurement_Required and then Value.Assessment_Run = 0 then
         return Make_Result (Not_Ready, "completed candidate assessment is missing", "qm.candidate.assessment");
      elsif Qualification_Required and then not Qualification_Present (Value) then
         return Make_Result
           (Not_Ready, "independent candidate qualification is missing", "qm.candidate.qualification");
      elsif Stage in Awaiting_Assessment | Verifying | Verified | Integration_Recovery
        and then (not Present (Value.Integration_Operation) or else not Present (Value.Integrated_Native_Source))
      then
         return Make_Result
           (Not_Ready, "exact integration operation and native source evidence is missing", "qm.candidate.integration");
      elsif Stage in Verified | Integration_Recovery and then not Present (Value.Final_Verification) then
         return Make_Result (Not_Ready, "final verification evidence is missing", "qm.candidate.final");
      end if;
      return Make_Result (Success);
   end Validate;

   function Preserves (Previous, Following : Evidence) return Boolean is
      function Kept (Before, After : Text) return Boolean is (Length (Before) = 0 or else Before = After);
   begin
      return Previous.Version = Following.Version and then Subject_Digest (Previous) = Subject_Digest (Following)
        and then Kept (Previous.Candidate_Id, Following.Candidate_Id)
        and then Kept (Previous.Manifest_Digest, Following.Manifest_Digest)
        and then Kept (Previous.Request_Digest, Following.Request_Digest)
        and then Kept (Previous.Candidate_Source, Following.Candidate_Source)
        and then (Previous.Assessment_Run = 0 or else Previous.Assessment_Run = Following.Assessment_Run)
        and then Kept (Previous.Preliminary_Report, Following.Preliminary_Report)
        and then (Length (Previous.Preliminary_Report) = 0 or else
                  Previous.Target_Satisfied = Following.Target_Satisfied)
        and then Kept (Previous.Qualification_Digest, Following.Qualification_Digest)
        and then Kept (Previous.Integration_Operation, Following.Integration_Operation)
        and then Kept (Previous.Integrated_Native_Source, Following.Integrated_Native_Source)
        and then Kept (Previous.Final_Verification, Following.Final_Verification);
   end Preserves;

   function Encode (Value : Evidence) return String is separate;
   procedure Decode (Payload : String; Value : out Evidence; Result : out Operation_Result) is separate;
end Quality_Manager.Candidates;
