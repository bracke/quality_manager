with Ada.Text_IO;

--  Explicitly simulated unsupported helper response. This fixture never opens a native store.
procedure QM_Native_Workflow_Incompatible_Fixture is
begin
   Ada.Text_IO.Put_Line ("{""schema_version"":2,""kind"":""native-workflow-response-v2""}");
end QM_Native_Workflow_Incompatible_Fixture;
