separate (Quality_Manager_Test_Suite.Test_Recovery_Contracts)
procedure Check_Contexts is
   package Contexts renames Quality_Manager.Recovery_Contexts;
   use type Quality_Manager.Policies.Permission_Map;
   Context, Decoded : Contexts.Context;

   procedure Refuse (Raw : String; Expected : Result_Kind := Integrity_Error) is
   begin
      Contexts.Decode (Contexts.Encode (Context), Decoded, Result);
      Assert (Result.Kind = Success, "seed valid retained recovery context before refusal");
      Contexts.Decode (Raw, Decoded, Result);
      Assert (Result.Kind = Expected and then Length (Decoded.Work_Id) = 0
              and then Length (Decoded.Recovery_Approval) = 0
              and then Decoded.Native = R.Binding'[others => Null_Unbounded_String],
              "malformed recovery context clears every retained authority reference: " & Message (Result));
   end Refuse;
begin
   Context.Work_Id := To_Unbounded_String ("work:recovery-context");
   Context.Recovery_Approval := To_Unbounded_String ("approval:separate-recovery");
   Context.Native := Value;
   Context.Global_Policy := Quality_Manager.Policies.Initial_Maximum;
   Context.Project_Policy := Quality_Manager.Policies.Initial_Maximum;
   Contexts.Decode (Contexts.Encode (Context), Decoded, Result);
   Assert (Result.Kind = Success and then Contexts.Encode (Decoded) = Contexts.Encode (Context)
           and then Decoded.Global_Policy.Permissions = Context.Global_Policy.Permissions
           and then Decoded.Project_Policy.Permissions = Context.Project_Policy.Permissions,
           "recovery context retains complete native original and every current policy permission");
   declare
      Raw : constant String := Contexts.Encode (Context);
   begin
      Refuse (Replace (Raw, """schema_version"":1", """schema_version"":2"), Incompatible_Contract);
      Refuse (Replace (Raw, "recovery-context-v1", "integration-context-v1"), Incompatible_Contract);
      Refuse (Replace (Raw, """schema_version"":1", """schema_version"":1,""schema_version"":1"));
      Refuse (Replace (Raw, """schema_version"":1", """schema_version"":1,""extra"":true"));
      Refuse (Replace (Raw, """work_id"":""work:recovery-context""", """work_id"":"""""));
      Refuse (Replace (Raw, """recovery_approval"":""approval:separate-recovery""", """recovery_approval"":null"));
      Refuse (Replace (Raw, """work_id"":""work:recovery-context""", """work_id"":""bad\nwork"""));
      Refuse (Replace (Raw, """permissions"":{", """permissions"":{""UNKNOWN"":""DENIED"","));
      Refuse (Replace (Raw, """ALLOWED""", """allowed"""));
      Refuse (Replace (Raw, """ALLOWED""", """UNKNOWN"""));
      Refuse (Replace (Raw, """digest"":", """unsupported"":true,""digest"":"));
      Refuse (Replace (Raw, """native_request"":{", """native_request"":null,""unused"":{"));
      Refuse ([1 .. Contexts.Maximum_Bytes + 1 => ' ']);
      Refuse ("[]");
      Refuse ("{}");
      Refuse (Raw & "{}");
   end;
end Check_Contexts;
