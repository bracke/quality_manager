with Jsonlib.Serializers;

separate (Quality_Manager.Candidates)
function Encode (Value : Evidence) return String is
   function Q (Item : Text) return String is ('"' & Jsonlib.Serializers.Escape (To_String (Item)) & '"');
   function N (Item : Natural) return String is
     (Ada.Strings.Fixed.Trim (Item'Image, Ada.Strings.Both));
begin
   return "{""version"":" & N (Value.Version)
     & ",""work_id"":" & Q (Value.Work_Id) & ",""work_digest"":" & Q (Value.Work_Digest)
     & ",""native_project"":" & Q (Value.Native.Project_Id)
     & ",""native_task"":" & Q (Value.Native.Task_Id)
     & ",""native_revision"":" & Q (Value.Native.Task_Revision)
     & ",""native_operation"":" & Q (Value.Native.Operation_Id)
     & ",""native_source"":" & Q (Value.Native.Source_Fingerprint)
     & ",""native_policy"":" & Q (Value.Native.Execution_Policy)
     & ",""native_generation"":" & Q
       (To_Unbounded_String (Ada.Strings.Fixed.Trim (Value.Native.Generation'Image, Ada.Strings.Both)))
     & ",""native_workspace"":" & Q (Value.Native.Workspace_Id)
     & ",""native_invocation"":" & Q (Value.Native.Invocation_Id)
     & ",""candidate_id"":" & Q (Value.Candidate_Id)
     & ",""manifest"":" & Q (Value.Manifest_Digest)
     & ",""request"":" & Q (Value.Request_Digest)
     & ",""candidate_source"":" & Q (Value.Candidate_Source)
     & ",""assessment_run"":" & N (Value.Assessment_Run)
     & ",""preliminary"":" & Q (Value.Preliminary_Report)
     & ",""target_satisfied"":" & (if Value.Target_Satisfied then "true" else "false")
     & ",""qualification"":" & Q (Value.Qualification_Digest)
     & ",""integration"":" & Q (Value.Integration_Operation)
     & ",""integrated_native_source"":" & Q (Value.Integrated_Native_Source)
     & ",""final_verification"":" & Q (Value.Final_Verification) & "}";
end Encode;
