with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Jsonlib.Serializers;

package body QM_Qualified_Integration_Fixture is
   package C renames Quality_Manager.Integration_Contracts;
   function Outcome
     (Value : C.Binding; Verification : String := "unavailable";
      Source : String := "native-integrated-source") return String is
      function Q (Text : String) return String is ('"' & Jsonlib.Serializers.Escape (Text) & '"');
      function V (Field : C.Binding_Field) return String is (Q (To_String (Value (Field))));
      Passed : constant Boolean := Verification = "succeeded";
      Failed : constant Boolean := Verification = "failed";
   begin
      return "{""schema_version"":1,""kind"":""qualified-integration-outcome-v1"",""integration_operation"":"
        & V (C.Integration_Operation) & ",""execution_operation"":" & V (C.Execution_Operation)
        & ",""candidate_id"":" & V (C.Candidate) & ",""project_identity"":" & V (C.Project)
        & ",""task_id"":" & V (C.Task_Id) & ",""execution_generation"":" & V (C.Generation)
        & ",""workspace_id"":" & V (C.Workspace) & ",""workspace_state"":""integrated"",""invocation_id"":"
        & V (C.Invocation) & ",""qualification_id"":" & V (C.Qualification)
        & ",""qualification_sha256"":" & V (C.Qualification_SHA256)
        & ",""coordinator_policy"":" & V (C.Coordinator_Policy)
        & ",""lease_resource"":" & V (C.Lease_Resource) & ",""lease_owner"":" & V (C.Lease_Owner)
        & ",""fence"":" & V (C.Fence) & ",""verification_state"":" & Q (Verification)
        & ",""verification_id"":" & Q ((if Passed then "VER-001" else ""))
        & ",""native"":{""schema_version"":1,""kind"":""work-operation"",""operation_id"":"
        & V (C.Execution_Operation) & ",""project_identity"":" & V (C.Project)
        & ",""source_fingerprint"":" & Q (Source) & ",""task_id"":" & V (C.Task_Id)
        & ",""task_revision"":" & V (C.Task_Revision) & ",""effective_task_revision"":" & V (C.Task_Revision)
        & ",""execution_policy"":" & V (C.Execution_Policy) & ",""execution_generation"":" & V (C.Generation)
        & ",""execution_state"":" & Q ((if Passed then "completed" elsif Failed then "failed" else "verifying"))
        & ",""native_task_state"":" & Q ((if Passed then "complete" elsif Failed then "failed" else "verification"))
        & ",""core_state"":" & Q ((if Passed then "complete" elsif Failed then "failed" else "verification"))
        & ",""ready"":false,""workspace_id"":"""",""workspace_state"":" & Q ((if Passed then "integrated" else "none"))
        & ",""result"":""integrated"",""diagnostics"":[],""audit_reference"":""OUTCOME-001""}}";
   end Outcome;
end QM_Qualified_Integration_Fixture;
