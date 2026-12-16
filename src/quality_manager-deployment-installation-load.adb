separate (Quality_Manager.Deployment.Installation)
procedure Load
  (Plan_Path, Policy_Path : String; Value : out Plan; Result : out Operation_Result) is
   Doc, Policy : D.Document;
begin
   Value := (others => <>);
   Validate_Policy (Policy_Path, Policy);
   Read (Plan_Path, Doc);
   Validate_Plan (Doc, Policy, Policy_Path);
   Require (Text (Doc, "bundle_sha256") = Bundle_Digest (Doc));
   declare
      Source : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Plan_Path);
   begin
      Require (Source = Jsonlib.Serializers.To_String (Doc));
      Value := (True, To_Unbounded_String (Source), To_Unbounded_String (GNAT.SHA256.Digest (Source)));
   end;
   Result := Make_Result (Success);
exception
   when Error : Invalid_Input | Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error
      | Ada.IO_Exceptions.Data_Error | Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result (Incompatible_Contract, "unsupported or changed deployment plan or policy: "
                             & Ada.Exceptions.Exception_Message (Error),
                             "qm.deployment.load");
end Load;
