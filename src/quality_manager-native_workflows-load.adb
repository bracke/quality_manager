separate (Quality_Manager.Native_Workflows)
procedure Load
  (Plan_Path, Policy_Path : String; Value : out Plan; Result : out Operation_Result) is
   Doc, Policy, Request, Native, Observed : D.Document;
begin
   Value := (others => <>);
   Read (Plan_Path, Doc);
   Decode (Doc, Policy_Path, Policy, Request, Native, Observed);
   declare
      Bytes : constant String := Jsonlib.Serializers.To_String (Doc);
   begin
      Value := (True, To_Unbounded_String (Bytes), To_Unbounded_String (GNAT.SHA256.Digest (Bytes)));
   end;
   Result := Make_Result (Success);
exception
   when Error : Invalid_Input | Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error
      | Ada.IO_Exceptions.Data_Error | Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result (Incompatible_Contract, "native workflow intent refused: "
                             & Ada.Exceptions.Exception_Message (Error));
end Load;
