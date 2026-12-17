separate (Quality_Manager.Native_Workflows)
procedure Prepare
  (Request_Path, Policy_Path : String; Value : out Plan; Result : out Operation_Result) is
   Request, Policy, Native, Observed, Doc : D.Document;
   Store : S.Store;
   Closed : Operation_Result;
   Before : Unbounded_String;
begin
   Value := (others => <>);
   Result := Make_Result (Incompatible_Contract, "complete independent native workflow evidence required");
   Validate_Policy (Policy_Path, Policy);
   Read (Request_Path, Request);
   Header (Request, "native-workflow-project-request", 4);
   Require (Text (Request, "project_path") = Text (Policy, "project_path")
            and then Text (Request, "expected_project_identity")'Length <= 128);
   Before := To_Unbounded_String (File_Digest (Request_Path) & File_Digest (Policy_Path));
   S.Open (Store, Text (Policy, "coordinator_database"), False, Result, Require_Existing => True);
   Require (Result.Kind = Success and then S.Identity (Store) = Text (Policy, "coordinator_identity"));
   S.Close (Store, Closed);
   Require (Closed.Kind = Success);
   Start (Native, "native-workflow-request-v1");
   Text (Native, "action", "inspect");
   Text (Native, "project_path", Text (Request, "project_path"));
   Text (Native, "expected_state", "unknown");
   Text (Native, "expected_project_identity", Text (Request, "expected_project_identity"));
   Text (Native, "operation_binding", Quality_Manager.Identities.Canonical_Digest
     ([Quality_Manager.Identities.Text_Value ("native-workflow-initialization-v1"),
       Quality_Manager.Identities.Text_Value (File_Digest (Request_Path)),
       Quality_Manager.Identities.Text_Value (File_Digest (Policy_Path))]));
   for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
     (["templates_root", "generic_sha256", "development_sha256"])
   loop
      Text (Native, Name, Text (Policy, Name));
   end loop;
   Text (Native, "expected_plan_sha256", "");
   Native.Set_Member (Native.Root, "allow_create", Native.New_Boolean (False));
   Invoke (Policy, Native, Observed);
   if Text (Observed, "state") = "missing" then
      Require (Text (Request, "expected_project_identity") = "");
      Text (Native, "action", "plan");
      Text (Native, "expected_state", "missing");
      Invoke (Policy, Native, Observed);
      Require (Text (Observed, "state") = "planned" and then Digest (Text (Observed, "plan_sha256")));
   else
      Require (Text (Observed, "state") = "existing"
               and then Text (Request, "expected_project_identity") = Text (Observed, "project_identity")
               and then Text (Observed, "project_identity")'Length > 0);
      Text (Native, "expected_state", "existing");
   end if;
   Start (Doc, "native-workflow-plan");
   Text (Doc, "request_path", Request_Path);
   Text (Doc, "request_sha256", File_Digest (Request_Path));
   Text (Doc, "policy_path", Policy_Path);
   Text (Doc, "policy_sha256", File_Digest (Policy_Path));
   Text (Doc, "request_json", Jsonlib.Serializers.To_String (Request));
   Text (Doc, "native_request_json", Jsonlib.Serializers.To_String (Native));
   Text (Doc, "observation_json", Jsonlib.Serializers.To_String (Observed));
   Require (To_String (Before) = File_Digest (Request_Path) & File_Digest (Policy_Path));
   Decode (Doc, Policy_Path, Policy, Request, Native, Observed);
   declare
      Bytes : constant String := Jsonlib.Serializers.To_String (Doc);
   begin
      Require (Bytes'Length <= Maximum_Plan);
      Value := (True, To_Unbounded_String (Bytes), To_Unbounded_String (GNAT.SHA256.Digest (Bytes)));
   end;
   Result := Make_Result (Success, "native workflow inspected and exact initialization intent prepared");
exception
   when Invocation_Interrupted =>
      S.Close (Store, Closed);
      Value := (others => <>);
      Result := Make_Result (Interrupted, "native workflow inspection interrupted without initialization");
   when Error : Invalid_Input | Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error
      | Ada.IO_Exceptions.Data_Error | Constraint_Error =>
      S.Close (Store, Closed);
      Value := (others => <>);
      Result := Make_Result (Incompatible_Contract, "native workflow planning refused: "
                             & Ada.Exceptions.Exception_Message (Error));
end Prepare;
