with QM_Qualified_Integration_Fixture;

separate (Quality_Manager_Test_Suite.Test_Integration_Contracts)
procedure Check_Outcomes is
   package Native renames Quality_Manager.Integrations.Runner;
   Response : Quality_Manager.Integrations.JSON_CLI.Response;
   Outcome : Native.Qualified_Outcome;
   use type Native.Verification_State;
   Encoded : constant String := QM_Qualified_Integration_Fixture.Outcome (Value);

   procedure Decode (Payload : String; Expected : Result_Kind := Integrity_Error) is
   begin
      Response := (Status => Make_Result (Success), Document => To_Unbounded_String (Payload), others => <>);
      Native.Decode_Qualified_Outcome (Response, Value, Outcome, Result);
      Assert (Result.Kind = Expected, "qualified outcome contract: " & Result.Kind'Image & " " & Message (Result));
      if Expected /= Success then
         Assert (Length (Outcome.Snapshot.Task_Id) = 0 and then Length (Outcome.Verification_Id) = 0,
                 "invalid outcome exposes no partial application or verification evidence");
      end if;
   end Decode;
begin
   Decode (Encoded, Success);
   Assert (Outcome.Verification = Native.Unavailable_Verification, "absent final verification stays explicit");
   Decode (QM_Qualified_Integration_Fixture.Outcome (Value, "succeeded"), Success);
   Assert (Outcome.Verification = Native.Succeeded_Verification, "consistent native final verification retained");
   Decode (QM_Qualified_Integration_Fixture.Outcome (Value, "failed"), Success);
   Assert (Outcome.Verification = Native.Failed_Verification, "negative native final verification retained");
   Decode (QM_Qualified_Integration_Fixture.Outcome (Value, "unknown"), Incompatible_Contract);
   Decode ("[]");
   Decode ("{}");
   Decode ("{""extra"":true," & Encoded (Encoded'First + 1 .. Encoded'Last));
   Decode ("{""fence"":""1""," & Encoded (Encoded'First + 1 .. Encoded'Last), Incompatible_Contract);
   Decode (Replace (Encoded, """schema_version"":1", """schema_version"":2"), Incompatible_Contract);
   Decode (Replace (Encoded, "qualified-integration-outcome-v1", "unknown-outcome"), Incompatible_Contract);
   Decode (Replace (Encoded, """workspace_state"":""integrated""", """workspace_state"":""active"""));
   Decode (Replace (Encoded, """diagnostics"":[]", """diagnostics"":false"));
   Decode (Replace (Encoded, """audit_reference"":""OUTCOME-001""", """audit_reference"":"""""));
   Decode (Replace (Encoded, """source_fingerprint"":""native-integrated-source""", """source_fingerprint"":"""""));
   Decode (Replace (Encoded, """verification_state"":""unavailable""", """verification_state"":""succeeded"""));
   Decode (Replace (Encoded, """verification_state"":""unavailable""", """verification_state"":""failed"""));
   for Field in C.Binding_Field loop
      if Field not in C.Baseline | C.Issuer | C.Original_Source_SHA256 | C.Project_Directory
        | C.Verifier_SHA256 | C.Workspace_Directory
      then
         if Field = C.Fence then
            Decode (Replace (Encoded, """fence"":""1""", """fence"":""2"""));
         else
            Decode (Replace (Encoded, To_String (Value (Field)), "substituted"));
         end if;
      end if;
   end loop;
   Response := (Status => Make_Result (Execution_Error), others => <>);
   Native.Decode_Qualified_Outcome (Response, Value, Outcome, Result);
   Assert (Result.Kind = Execution_Error, "transport failure is never promoted to an integration outcome");
end Check_Outcomes;
