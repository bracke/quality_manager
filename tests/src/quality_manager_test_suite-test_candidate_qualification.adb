separate (Quality_Manager_Test_Suite)
procedure Test_Candidate_Qualification (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package Q renames Quality_Manager.Qualification;
   package C renames Quality_Manager.Candidates;
   use Quality_Manager.Results;
   use type Q.Gate_State;
   Value, Changed : Q.Request;
   Verdict : Q.Decision;
   Result : Operation_Result;
   Now : constant Interfaces.Unsigned_64 := 100;

   function Digest (Label : String) return Unbounded_String is
     (To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
       ([Quality_Manager.Identities.Text_Value (Label)])));

   procedure Evaluate (Expected : Result_Kind := Success; At_Time : Interfaces.Unsigned_64 := Now) is
   begin
      Q.Evaluate (Changed, At_Time, Verdict, Result);
      Assert (Result.Kind = Expected and then Verdict.Qualified = (Expected = Success),
              "complete qualification: " & Result.Kind'Image & " " & Message (Result));
      if Expected /= Success then
         Assert (Length (Verdict.Digest) = 0 and then Verdict.Valid_Until = 0,
                 "failed conjunction produces no qualified evidence identity or validity");
      end if;
   end Evaluate;

   function Substitute (Payload, Before, After : String) return String is
      Cut : constant Natural := Ada.Strings.Fixed.Index (Payload, Before);
   begin
      Assert (Cut > 0, "codec mutation identifies an actual contract field");
      return Payload (Payload'First .. Cut - 1) & After & Payload (Cut + Before'Length .. Payload'Last);
   end Substitute;

   procedure Refuse_Document (Payload : String; Expected : Result_Kind := Integrity_Error) is
      Loaded : Q.Request;
   begin
      Q.Decode (Payload, Loaded, Result);
      Assert (Result.Kind = Expected and then Length (Loaded.Candidate.Work_Id) = 0,
              "qualification codec refuses malformed or unsupported evidence: " & Result.Kind'Image);
   end Refuse_Document;
begin
   --  Independent producer receipts are simulated for this pure predicate test, not programme certification.
   Value.Candidate :=
     (Work_Id => To_Unbounded_String ("work:qualification"), Work_Digest => Digest ("work"),
      Native =>
        (Project_Id => To_Unbounded_String ("native-project"), Task_Id => To_Unbounded_String ("TASK-001"),
         Task_Revision => To_Unbounded_String ("revision-1"), Operation_Id => To_Unbounded_String ("native-operation"),
         Source_Fingerprint => To_Unbounded_String ("native-original-source"),
         Execution_Policy => To_Unbounded_String ("native-policy"), Generation => 1,
         Workspace_Id => To_Unbounded_String ("WS-001"), Invocation_Id => To_Unbounded_String ("INV-001")),
      Candidate_Id => Digest ("candidate"), Manifest_Digest => Digest ("manifest"),
      Request_Digest => Digest ("request"), Candidate_Source => To_Unbounded_String ("aq-candidate-source"),
      Assessment_Run => 2,
      Preliminary_Report => To_Unbounded_String ("preliminary-candidate-sha256-v1:" & To_String (Digest ("report"))),
      Target_Satisfied => True, others => <>);
   Value.Policy_Digest := To_Unbounded_String (Q.Policy_Binding ("effective-policy"));
   Value.Lease_Resource := To_Unbounded_String ("project-execution:qualified-project-digest");
   Value.Lease_Owner := To_Unbounded_String ("coordinator-owner");
   Value.Lease_Generation := 3;
   Value.Checked_At := Now;
   Value.Valid_Until := Now + 30;
   for Gate in Q.Gate_Kind loop
      Value.Gates (Gate) :=
        (Producer => Q.Expected_Producer (Gate), State => Q.Satisfied,
         Subject_Digest => To_Unbounded_String (C.Qualification_Binding (Value.Candidate)),
         Policy_Digest => Value.Policy_Digest,
         Evidence_Id => To_Unbounded_String ("independent-fixture:" & Gate'Image),
         Evidence_Digest => Digest ("independent-fixture:" & Gate'Image),
         Observed_At => Now - 1, Valid_Until => Now + 60, others => <>);
   end loop;
   declare
      Payload : constant String := Q.Encode (Value);
      Loaded : Q.Request;
   begin
      Q.Decode (Payload, Loaded, Result);
      Assert (Result.Kind = Success and then Q.Encode (Loaded) = Payload
                and then Q.Request_Digest (Loaded) = Q.Request_Digest (Value),
              "complete qualification and all seven witnesses round trip exactly");
      Refuse_Document ("");
      Refuse_Document ("{}");
      Refuse_Document (Payload (Payload'First .. Payload'Last - 1));
      Refuse_Document ("{""extra"":true," & Payload (Payload'First + 1 .. Payload'Last));
      Refuse_Document ("{""schema_version"":1," & Payload (Payload'First + 1 .. Payload'Last));
      Refuse_Document (Substitute (Payload, "candidate-qualification-v1", "candidate-qualification-v2"),
                       Incompatible_Contract);
      Refuse_Document (Substitute (Payload, """schema_version"":1", """schema_version"":2"),
                       Incompatible_Contract);
      Refuse_Document (Substitute (Payload, """producer"":""NATIVE_VERIFIER""", """producer"":""MODEL_SAYS_OK"""),
                       Incompatible_Contract);
      Refuse_Document (Substitute (Payload, """state"":""SATISFIED""", """state"":""SKIPPED"""),
                       Incompatible_Contract);
      Refuse_Document (Substitute (Payload, """producer"":""NATIVE_VERIFIER""",
                                   """extra"":true,""producer"":""NATIVE_VERIFIER"""));
      Refuse_Document (Substitute (Payload, """lease_generation"":""3""", """lease_generation"":3"));
      Refuse_Document (Substitute (Payload, """lease_generation"":""3""", """lease_generation"":""03"""));
      Refuse_Document (Substitute (Payload, """lease_owner"":""coordinator-owner""", """lease_owner"":false"));
      Refuse_Document (Substitute (Payload, """version"":1,""work_id""", """version"":2,""work_id"""),
                       Incompatible_Contract);
   end;
   Changed := Value;
   Evaluate;
   Assert ((for all Passed of Verdict.Gates => Passed) and then Length (Verdict.Digest) = 64
             and then Verdict.Valid_Until = Now + 30,
           "all independently bound gates produce a complete inspectable receipt identity");
   Assert (To_String (Verdict.Digest) = Q.Request_Digest (Value), "accepted conjunction binds the complete request");
   Evaluate;
   Assert (To_String (Verdict.Digest) = Q.Request_Digest (Value), "qualification replay is deterministic");
   for Gate in Q.Gate_Kind loop
      for State in Q.Missing_Evidence .. Q.Unresolved loop
         if State /= Q.Satisfied then
            Changed.Gates (Gate).State := State;
            Evaluate (if State = Q.Rejected then Negative_Result else Not_Ready);
            Assert (not Verdict.Gates (Gate), "every mandatory obligation fails independently: " & Gate'Image);
            Changed := Value;
         end if;
      end loop;
      Changed.Gates (Gate).Producer := Q.Coding_Model;
      Evaluate (Not_Ready); Changed := Value;
      Changed.Gates (Gate).Version := 2;
      Evaluate (Incompatible_Contract); Changed := Value;
      Changed.Gates (Gate).Evidence_Id := Null_Unbounded_String;
      Evaluate (Not_Ready); Changed := Value;
      Changed.Gates (Gate).Evidence_Id := To_Unbounded_String ("   ");
      Evaluate (Not_Ready); Changed := Value;
      Changed.Gates (Gate).Evidence_Digest := To_Unbounded_String ("missing-bytes");
      Evaluate (Not_Ready); Changed := Value;
      Changed.Gates (Gate).Subject_Digest := Digest ("other-candidate");
      Evaluate (Stale_Evidence); Changed := Value;
      Changed.Gates (Gate).Policy_Digest := Digest ("other-policy");
      Evaluate (Stale_Evidence); Changed := Value;
      Changed.Gates (Gate).Observed_At := Now + 1;
      Evaluate (Stale_Evidence); Changed := Value;
      Changed.Gates (Gate).Valid_Until := Now;
      Evaluate (Stale_Evidence); Changed := Value;
      Changed.Gates (Gate).Valid_Until := Now + 10;
      Evaluate;
      Assert (Verdict.Valid_Until = Now + 10, "earliest gate expiry bounds the complete qualification");
      Assert (Verdict.Digest /= To_Unbounded_String (Q.Request_Digest (Value)),
              "witness validity binds receipt identity");
      Changed := Value;
   end loop;
   Changed.Version := 2; Evaluate (Incompatible_Contract); Changed := Value;
   Changed.Candidate.Version := 2; Evaluate (Incompatible_Contract); Changed := Value;
   Changed.Candidate.Target_Satisfied := False; Evaluate (Negative_Result); Changed := Value;
   Changed.Candidate.Assessment_Run := 0; Evaluate (Not_Ready); Changed := Value;
   Changed.Candidate.Qualification_Digest := Digest ("later-progress"); Evaluate (Invalid_Request); Changed := Value;
   Changed.Policy_Digest := Null_Unbounded_String; Evaluate (Not_Ready); Changed := Value;
   Changed.Lease_Owner := Null_Unbounded_String; Evaluate (Not_Ready); Changed := Value;
   Changed.Lease_Resource := Null_Unbounded_String; Evaluate (Not_Ready); Changed := Value;
   Changed.Lease_Generation := 0; Evaluate (Not_Ready); Changed := Value;
   Changed.Checked_At := Now + 1; Evaluate (Stale_Evidence); Changed := Value;
   Changed.Valid_Until := Now; Evaluate (Stale_Evidence); Changed := Value;
   Changed.Valid_Until := 0; Evaluate (Stale_Evidence); Changed := Value;
   Changed.Candidate.Native.Generation := 2; Evaluate (Stale_Evidence); Changed := Value;
   Changed.Candidate.Candidate_Source := To_Unbounded_String ("substituted-source");
   Evaluate (Stale_Evidence); Changed := Value;
   Evaluate (Stale_Evidence, Now + 30);
   Changed := Value;
   Changed.Gates (Q.Native).State := Q.Rejected;
   Changed.Gates (Q.Impact).Version := 2;
   Evaluate (Incompatible_Contract);
   Changed := Value;
   Changed.Gates (Q.Impact).State := Q.Unresolved;
   Evaluate (Not_Ready);
   Assert (Verdict.Gates (Q.Native) and then Verdict.Gates (Q.Target) and then not Verdict.Gates (Q.Impact),
           "passing native and target evidence cannot substitute for unresolved downstream impact");
end Test_Candidate_Qualification;
