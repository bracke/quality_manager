separate (Quality_Manager.Deployment.Installation)
procedure Prepare
  (Config_Path, Evidence_Path, Request_Path, Policy_Path : String;
   Value : out Plan; Result : out Operation_Result) is
   Policy, Request, Doc : D.Document;
   Settings : Quality_Manager.Config.Settings;
   Observed : Observation;
   Before : Unbounded_String;
   Store : S.Store;
   Closed : Operation_Result;
begin
   Value := (others => <>);
   Result := Make_Result (Invalid_Request, "missing or invalid deployment planning inputs", "qm.deployment.plan");
   Validate_Policy (Policy_Path, Policy);
   Read (Request_Path, Request);
   Header (Request, "deployment-installation-request", 9);
   Existing_Path (Config_Path);
   Existing_Path (Evidence_Path);
   Before := To_Unbounded_String (File_Digest (Config_Path) & File_Digest (Evidence_Path)
                                 & File_Digest (Request_Path) & File_Digest (Policy_Path));
   Require (File_Digest (Evidence_Path) = Hash_Field (Policy, "evidence_sha256"));
   Quality_Manager.Config.Load_Production
     (Config_Path, Text (Policy, "deployment_identity"), Settings, Result);
   if Result.Kind /= Success then return; end if;
   Require (To_String (Settings.Production.Root) = Text (Policy, "root"));
   Quality_Manager.Deployment.Evidence.Inspect (Settings, Evidence_Path, Observed, Result);
   if Result.Kind /= Success then return; end if;
   Require (Accepted (Observed));
   S.Open (Store, To_String (Settings.Coordinator_Database), False, Result);
   if Result.Kind /= Success then return; end if;
   declare
      Identity : constant String := S.Identity (Store);
   begin
      S.Close (Store, Closed);
      Require (Closed.Kind = Success and then Identity = Text (Policy, "coordinator_identity"));
   end;
   Doc.Set_Root (Doc.New_Object);
   Doc.Insert (Doc.Root, "schema_version", Doc.New_Integer (1));
   Set_Text (Doc, "kind", "deployment-installation-plan");
   Set_Text (Doc, "deployment_identity", Text (Policy, "deployment_identity"));
   Set_Text (Doc, "root", Text (Policy, "root"));
   Set_Text (Doc, "coordinator_identity", Text (Policy, "coordinator_identity"));
   Set_Text (Doc, "coordinator_database", To_String (Settings.Coordinator_Database));
   Set_Text (Doc, "config_path", Config_Path);
   Set_Text (Doc, "config_sha256", File_Digest (Config_Path));
   Set_Text (Doc, "evidence_path", Evidence_Path);
   Set_Text (Doc, "evidence_sha256", File_Digest (Evidence_Path));
   Set_Text (Doc, "request_path", Request_Path);
   Set_Text (Doc, "request_sha256", File_Digest (Request_Path));
   Set_Text (Doc, "policy_path", Policy_Path);
   Set_Text (Doc, "policy_sha256", File_Digest (Policy_Path));
   for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
     (["mode", "user", "group", "coordinator_source", "coordinator_sha256",
       "identity_helper_source", "identity_helper_sha256"])
   loop
      Set_Text (Doc, Name, Text (Request, Name));
   end loop;
   Set_Text (Doc, "inspection_sha256", Fingerprint (Observed));
   Set_Text (Doc, "bundle_sha256", Bundle_Digest (Doc));
   Set_Text (Doc, "bundle_path", Text (Policy, "root") & "/releases/" & Text (Doc, "bundle_sha256"));
   Validate_Plan (Doc, Policy, Policy_Path);
   Require (To_String (Before) = File_Digest (Config_Path) & File_Digest (Evidence_Path)
            & File_Digest (Request_Path) & File_Digest (Policy_Path));
   declare
      Encoded : constant String := Jsonlib.Serializers.To_String (Doc);
   begin
      Require (Encoded'Length <= Maximum_Plan and then (for all C of Encoded => C not in ASCII.LF | ASCII.CR));
      Value := (True, To_Unbounded_String (Encoded), To_Unbounded_String (GNAT.SHA256.Digest (Encoded)));
   end;
   Result := Make_Result (Success);
exception
   when Error : Invalid_Input | Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error
      | Ada.IO_Exceptions.Data_Error | Constraint_Error =>
      S.Close (Store, Closed);
      Value := (others => <>);
      Result := Make_Result (Incompatible_Contract, "incomplete, changed or unsupported deployment inputs: "
                             & Ada.Exceptions.Exception_Message (Error),
                             "qm.deployment.plan");
end Prepare;
