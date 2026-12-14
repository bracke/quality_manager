with Quality_Manager.Recovery_Contracts;
with Quality_Manager.Recovery_Contexts;

separate (Quality_Manager_Test_Suite)
procedure Test_Recovery_Contracts (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package C renames Quality_Manager.Integration_Contracts;
   package R renames Quality_Manager.Recovery_Contracts;
   use Quality_Manager.Results;
   use type R.Binding;
   use type R.Binding_Field;
   Original : C.Binding;
   Value, Changed, Loaded : R.Binding;
   Result : Operation_Result;

   procedure Bind_Original (Target : in out R.Binding; Source : C.Binding) is
   begin
      Target (R.Execution_Operation) := Source (C.Execution_Operation);
      Target (R.Integration_Operation) := Source (C.Integration_Operation);
      Target (R.Generation) := Source (C.Generation);
      Target (R.Invocation) := Source (C.Invocation);
      Target (R.Project) := Source (C.Project);
      Target (R.Project_Directory) := Source (C.Project_Directory);
      Target (R.Task_Id) := Source (C.Task_Id);
      Target (R.Task_Revision) := Source (C.Task_Revision);
      Target (R.Workspace) := Source (C.Workspace);
      Target (R.Integration_Request) := To_Unbounded_String (C.Canonical_Binding (Source));
      Target (R.Integration_Request_SHA256) := To_Unbounded_String (C.Request_Digest (Source));
   end Bind_Original;

   function Replace (Payload, Before, After : String) return String is
      Cut : constant Natural := Ada.Strings.Fixed.Index (Payload, Before);
   begin
      Assert (Cut > 0, "recovery wire test mutation names an existing field");
      return Payload (Payload'First .. Cut - 1) & After & Payload (Cut + Before'Length .. Payload'Last);
   end Replace;

   procedure Check_Contexts is separate;

   procedure Refuse (Payload : String; Expected : Result_Kind := Integrity_Error) is
   begin
      R.Decode_Request (R.Encode_Request (Value), Loaded, Result);
      R.Decode_Request (Payload, Loaded, Result);
      Assert (Result.Kind = Expected and then Loaded = R.Binding'[others => Null_Unbounded_String],
              "malformed recovery request leaks no partial binding: " & Result.Kind'Image & " " & Message (Result));
   end Refuse;

   procedure Bad_Field (Field : R.Binding_Field; Raw : String) is
   begin
      Changed := Value;
      Changed (Field) := To_Unbounded_String (Raw);
      Refuse (R.Encode_Request (Changed));
   end Bad_Field;

   procedure Check_Original_Binding is
      Other : C.Binding := Original;
      Rebound : R.Binding := Value;
      type Fields is array (Positive range <>) of R.Binding_Field;
      Common : constant Fields :=
        [R.Execution_Operation, R.Integration_Operation, R.Generation, R.Invocation, R.Project,
         R.Project_Directory, R.Task_Id, R.Task_Revision, R.Workspace];
   begin
      Assert (R.Matches_Integration (Value, Original), "recovery matches the exact independently retained original");
      Other (C.Baseline) := To_Unbounded_String ("different-original-baseline");
      Bind_Original (Rebound, Other);
      R.Decode_Request (R.Encode_Request (Rebound), Loaded, Result);
      Assert (Result.Kind = Success and then not R.Matches_Integration (Loaded, Original),
              "a self-consistent substitute original was trusted as retained integration provenance");
      for Field of Common loop
         Changed := Value;
         Changed (Field) := To_Unbounded_String
           (if Field = R.Generation then "2"
            elsif Field = R.Project_Directory then "/tmp/another-project" else "another-native-reference");
         Assert (not R.Matches_Integration (Changed, Original),
                 "recovery outer native fact substituted its actual original: " & R.Field_Name (Field));
      end loop;
      Changed := Value;
      Changed (R.Issuer) := To_Unbounded_String ("current-recovery-issuer");
      Changed (R.Verifier_SHA256) := To_Unbounded_String ([1 .. 64 => 'f']);
      Changed (R.Coordinator_Policy) := To_Unbounded_String ([1 .. 64 => 'e']);
      Assert (R.Matches_Integration (Changed, Original),
              "original provenance comparison confused current recovery authority with historical authority");
      Other := Original;
      Other (C.Original_Source_SHA256) := To_Unbounded_String ([1 .. 64 => 'e']);
      Rebound := Value;
      Bind_Original (Rebound, Other);
      R.Decode_Request (R.Encode_Request (Rebound), Loaded, Result);
      Assert (Result.Kind = Success and then Loaded = Rebound and then R.Matches_Integration (Loaded, Other)
              and then not R.Matches_Integration (Loaded, Original),
              "recovery must preserve the exact v2 original request and its v2 digest domain");
      Rebound (R.Integration_Request) := To_Unbounded_String
        (Replace (To_String (Rebound (R.Integration_Request)),
                  "schema_version 1" & ASCII.LF & "2" & ASCII.LF,
                  "schema_version 1" & ASCII.LF & "3" & ASCII.LF));
      Refuse (R.Encode_Request (Rebound));
   end Check_Original_Binding;

   procedure Check_Complete_Bounds is
      Encoded : constant String := R.Encode_Request (Value);
      Large_Original : C.Binding := Original;
      Large : R.Binding := Value;
      Raised : Boolean := False;
      Payload : Unbounded_String;
   begin
      R.Decode_Request ([1 .. R.Maximum_Request_Bytes - Encoded'Length => ' '] & Encoded, Loaded, Result);
      Assert (Result.Kind = Success and then Loaded = Value,
              "complete recovery envelope at its published bound was truncated or refused");
      Refuse ([1 .. R.Maximum_Request_Bytes - Encoded'Length + 1 => ' '] & Encoded);
      Large_Original (C.Baseline) := To_Unbounded_String ([1 .. 4_096 => 'b']);
      Large_Original (C.Execution_Policy) := To_Unbounded_String ([1 .. 4_096 => 'p']);
      Bind_Original (Large, Large_Original);
      Assert (Length (Large (R.Integration_Request)) > 4_096, "large original fixture crosses the scalar text bound");
      R.Decode_Request (R.Encode_Request (Large), Loaded, Result);
      Assert (Result.Kind = Success and then Loaded = Large and then R.Matches_Integration (Loaded, Large_Original),
              "complete embedded original record was treated as a short single-line scalar");
      Large (R.Integration_Request) := To_Unbounded_String ([1 .. R.Maximum_Record_Bytes => 'x']);
      begin
         Payload := To_Unbounded_String (R.Encode_Request (Large));
      exception
         when Constraint_Error => Raised := True;
      end;
      Assert (Raised and then Length (Payload) = 0, "oversized complete native record was emitted or truncated");
   end Check_Complete_Bounds;

   procedure Check_Decision is
      Document : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse (R.Encode_Claim (Value), Document, Error);
      Assert (not Jsonlib.Errors.Failed (Error) and then Document.Length (Document.Root) = 12,
              "recovery claim does not contain exactly its twelve native members");
      Jsonlib.Parsers.Parse (R.Encode_Authorization (Value, 100, 400, [1 .. 64 => 'e']), Document, Error);
      Assert (not Jsonlib.Errors.Failed (Error) and then Document.Length (Document.Root) = 8
              and then Document.As_String (Document.Member (Document.Root, "kind"))
                = "qualified-recovery-authorization-v1",
              "recovery decision lost its distinct eight-member authorization domain");
      for Invalid in 1 .. 5 loop
         declare
            Payload : Unbounded_String;
            Raised : Boolean := False;
         begin
            begin
               Payload := To_Unbounded_String (R.Encode_Authorization
                 (Value, (if Invalid = 1 then 0 else 100),
                  (case Invalid is when 2 => 100, when 3 => 99, when 4 => 401, when others => 200),
                  (if Invalid = 5 then "not-a-sha256" else [1 .. 64 => 'e'])));
            exception
               when Constraint_Error => Raised := True;
            end;
            Assert (Raised and then Length (Payload) = 0, "invalid recovery decision was emitted");
         end;
      end loop;
   end Check_Decision;

   procedure Check_Outcomes is
      package N renames Quality_Manager.Integrations.Runner;
      use type N.Restoration_State;
      Response : Quality_Manager.Integrations.JSON_CLI.Response;
      Outcome : N.Recovery_Outcome;
      Payload : Unbounded_String := To_Unbounded_String
        ("{""schema_version"":1,""kind"":""qualified-recovery-outcome-v1""");
      Authorization : constant String := [1 .. 64 => 'e'];

      procedure Put (Name, Raw : String) is
      begin
         Append (Payload, ",""" & Name & """:""" & Jsonlib.Serializers.Escape (Raw) & '"');
      end Put;

      procedure Decode (Raw : String; Expected : Result_Kind := Success) is
      begin
         Response.Document := To_Unbounded_String (Raw);
         N.Decode_Recovery_Outcome (Response, Value, Original, Authorization, Outcome, Result);
         Assert (Result.Kind = Expected, "recovery outcome: " & Result.Kind'Image & " " & Message (Result));
         if Result.Kind /= Success then
            Assert (Outcome.State = N.Unavailable_Restoration and then Length (Outcome.Resulting_Source) = 0,
                    "recovery outcome refusal leaked prior positive or partial evidence");
         end if;
      end Decode;

      procedure Check_Transport is
         Directory : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-recovery-transport-test-");
         Runner : N.Adapter;
         Reply : Quality_Manager.Integrations.JSON_CLI.Response;
         Claim_Path : Unbounded_String;
         Evidence : N.Recovery_Evidence;

         procedure Write (Name, Raw : String) is
            File : Ada.Text_IO.File_Type;
         begin
            Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Directory & '/' & Name);
            Ada.Text_IO.Put (File, Raw);
            Ada.Text_IO.Close (File);
         end Write;

         procedure Run (Mode : String; Expected : Result_Kind) is
         begin
            Write ("mode.txt", Mode);
            N.Recover_Qualified (Runner, Value, Reply, 10);
            Assert (Reply.Status.Kind = Expected,
                    "simulated recovery transport " & Mode & ": " & Message (Reply.Status));
         end Run;

         procedure Check_Evidence (Mode : String; Expected : Result_Kind := Integrity_Error) is
         begin
            Write ("mode.txt", Mode);
            N.Read_Recovery_Evidence (Runner, Original, Evidence, Result);
            Assert (Result.Kind = Expected, "native SDK evidence transport: " & Mode & " " & Message (Result));
            if Expected /= Success then
               Assert (Length (Evidence.Preimage_SHA256) = 0 and then Length (Evidence.Configuration) = 0
                       and then Length (Evidence.Issuer) = 0 and then Length (Evidence.Verifier_SHA256) = 0,
                       "invalid native SDK evidence clears every previously decoded field");
            end if;
         end Check_Evidence;
      begin
         Assert (Directory'Length > 0, "simulated recovery transport has a private working directory");
         Write ("expected.json", R.Encode_Request (Value));
         Write ("outcome.json", To_String (Payload));
         N.Initialize (Runner, Ada.Directories.Full_Name ("bin/qm_recovery_native_fixture"), Directory);
         N.Read_Recovery_Evidence (Runner, Original, Evidence, Result);
         Assert (Result.Kind = Not_Ready, "unconfigured SDK evidence capture refuses before external invocation");
         N.Initialize
           (Runner, Ada.Directories.Full_Name ("bin/qm_recovery_native_fixture"), Directory,
            Evidence_Executable => Ada.Directories.Full_Name ("bin/qm_recovery_native_fixture"));
         Check_Evidence ("normal", Success);
         Assert (Evidence.Preimage_SHA256 = Value (R.Preimage_SHA256)
                 and then Evidence.Configuration = Value (R.Configuration) and then Evidence.Issuer = Value (R.Issuer)
                 and then Evidence.Verifier_SHA256 = Value (R.Verifier_SHA256),
                 "SDK evidence binds complete retained original and every current native authority field");
         Check_Evidence ("evidence-original");
         Check_Evidence ("evidence-hash");
         Check_Evidence ("evidence-empty");
         Check_Evidence ("evidence-control");
         Check_Evidence ("evidence-missing");
         Check_Evidence ("evidence-extra");
         Check_Evidence ("evidence-version", Incompatible_Contract);
         Run ("legacy-only", Incompatible_Contract);
         Run ("bad-contract", Incompatible_Contract);
         Run ("missing-command", Incompatible_Contract);
         Assert (not Ada.Directories.Exists (Directory & "/claim-path.txt"),
                 "missing native recovery capability cannot dispatch any source command");
         Run ("normal", Success);
         Assert (To_String (Reply.Document) = To_String (Payload) & ASCII.LF,
                 "recovery transport retains complete owner stdout bytes including its final newline");
         N.Decode_Recovery_Outcome (Reply, Value, Original, Authorization, Outcome, Result);
         Assert (Result.Kind = Success and then Outcome.State = N.Restored, "decode simulated recovery transport");
         declare
            File : Ada.Text_IO.File_Type;
         begin
            Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Directory & "/claim-path.txt");
            Claim_Path := To_Unbounded_String (Ada.Text_IO.Get_Line (File));
            Ada.Text_IO.Close (File);
         end;
         Assert (not Ada.Directories.Exists (To_String (Claim_Path))
                 and then not Ada.Directories.Exists (Ada.Directories.Containing_Directory (To_String (Claim_Path))),
                 "completed recovery transport removes private claim and directory");
         Write ("outcome.json", Replace (To_String (Payload), """restored""", """aborted"""));
         Run ("negative", Negative_Result);
         N.Decode_Recovery_Outcome (Reply, Value, Original, Authorization, Outcome, Result);
         Assert (Result.Kind = Success and then Outcome.State = N.Aborted, "negative native transport stays aborted");
         Run ("response-loss", Invalid_Request);
         Changed := Value;
         Changed (R.Preimage_SHA256) := Null_Unbounded_String;
         N.Recover_Qualified (Runner, Changed, Reply, 10);
         Assert (Reply.Status.Kind = Integrity_Error, "invalid recovery binding refuses before dispatch");
         Ada.Directories.Delete_Tree (Directory);
      end Check_Transport;
   begin
      for Field in R.Binding_Field loop
         if Field in R.Recovery_Operation | R.Integration_Operation | R.Execution_Operation | R.Preimage_SHA256
           | R.Integration_Outcome_SHA256 | R.Integrated_Source | R.Failure_Id | R.Failure_SHA256
           | R.Coordinator_Policy | R.Lease_Resource | R.Lease_Owner | R.Fence
         then Put (R.Field_Name (Field), To_String (Value (Field))); end if;
      end loop;
      Put ("candidate_id", To_String (Original (C.Candidate)));
      Put ("project_identity", To_String (Value (R.Project)));
      Put ("task_id", To_String (Value (R.Task_Id)));
      Put ("execution_generation", To_String (Value (R.Generation)));
      Put ("workspace_id", To_String (Value (R.Workspace)));
      Put ("invocation_id", To_String (Value (R.Invocation)));
      Put ("authorization_id", Authorization);
      Put ("resulting_source", To_String (Original (C.Baseline)));
      Put ("restoration_state", "restored");
      Put ("native_preparation_state", "failed");
      Put ("remediation_verification_state", "failed");
      Append (Payload, '}');
      Response.Status := Make_Result (Success);
      Response.Exit_Status := 0;
      Decode (To_String (Payload));
      Assert (Outcome.State = N.Restored and then Outcome.Resulting_Source = Original (C.Baseline),
              "positive recovery must restore the exact original baseline");
      declare
         Document : Jsonlib.Documents.Document;
         Error : Jsonlib.Errors.Error_Info;
      begin
         Jsonlib.Parsers.Parse (To_String (Payload), Document, Error);
         Assert (not Jsonlib.Errors.Failed (Error) and then Document.Length (Document.Root) = 25,
                 "recovery outcome fixture must cover all 25 native members");
         for Index in 1 .. Document.Length (Document.Root) loop
            declare
               Name : constant String := Document.Name (Document.Root, Index);
               Before : constant String := '"' & Name & """:";
            begin
               if Name not in "kind" | "schema_version" then
                  declare
                     Raw : constant String := Document.As_String (Document.Member (Document.Root, Name));
                  begin
                     Decode (Replace (To_String (Payload), Before & '"' & Jsonlib.Serializers.Escape (Raw) & '"',
                                      Before & """substituted"""),
                             (if Name = "restoration_state" then Incompatible_Contract else Integrity_Error));
                  end;
               end if;
            end;
         end loop;
      end;
      Decode (Replace (To_String (Payload), """schema_version"":1", """schema_version"":2"),
              Incompatible_Contract);
      Decode (Replace (To_String (Payload), "qualified-recovery-outcome-v1", "qualified-integration-outcome-v1"),
              Incompatible_Contract);
      Decode (Replace (To_String (Payload), """schema_version"":1", """schema_version"":1,""extra"":true"),
              Integrity_Error);
      Decode (Replace (To_String (Payload), """schema_version"":1", """schema_version"":1,""schema_version"":1"),
              Integrity_Error);
      Decode ([1 .. 65_537 => ' '], Integrity_Error);
      Decode ("[]", Integrity_Error);
      Decode ("{}", Integrity_Error);
      Decode (Replace (To_String (Payload), """restored""", """aborted"""), Integrity_Error);
      Response.Status := Make_Result (Negative_Result);
      Response.Exit_Status := 6;
      Decode (To_String (Payload), Integrity_Error);
      Decode (Replace (To_String (Payload), """restored""", """aborted"""));
      Assert (Outcome.State = N.Aborted, "negative recovery must retain aborted restoration");
      Decode (Replace (To_String (Payload), """restored""", """intervention_required"""));
      Assert (Outcome.State = N.Intervention_Required, "uncertain restoration requires intervention");
      Response.Status := Make_Result (Temporarily_Unavailable);
      Decode (To_String (Payload), Temporarily_Unavailable);
      Check_Transport;
   end Check_Outcomes;
begin
   for Field in C.Binding_Field loop
      Original (Field) := To_Unbounded_String (C.Field_Name (Field) & "-fixture");
   end loop;
   Original (C.Candidate) := To_Unbounded_String ([1 .. 64 => 'a']);
   Original (C.Coordinator_Policy) := To_Unbounded_String ([1 .. 64 => 'b']);
   Original (C.Qualification_SHA256) := To_Unbounded_String ([1 .. 64 => 'c']);
   Original (C.Verifier_SHA256) := To_Unbounded_String ([1 .. 64 => 'd']);
   Original (C.Original_Source_SHA256) := Null_Unbounded_String;
   Original (C.Generation) := To_Unbounded_String ("18446744073709551615");
   Original (C.Fence) := To_Unbounded_String ("1");
   Original (C.Project_Directory) := To_Unbounded_String ("/tmp/native-project");
   Original (C.Workspace_Directory) := To_Unbounded_String ("/tmp/native-project/.model_runner/workspaces/one");
   Assert (C.Request_Digest (Original) = "64a715783efbe8e68eeb4420b0e6d1c40a7fe96ca2383180c253598108c84419",
           "factoring original canonical serialization changed the qualified A13 digest");
   for Field in R.Binding_Field loop
      Value (Field) := To_Unbounded_String (R.Field_Name (Field) & "-fixture");
   end loop;
   Bind_Original (Value, Original);
   Value (R.Coordinator_Policy) := To_Unbounded_String ([1 .. 64 => 'b']);
   Value (R.Failure_SHA256) := To_Unbounded_String ([1 .. 64 => 'f']);
   Value (R.Integration_Outcome_SHA256) := To_Unbounded_String ([1 .. 64 => 'e']);
   Value (R.Preimage_SHA256) := To_Unbounded_String ([1 .. 64 => 'a']);
   Value (R.Verifier_SHA256) := To_Unbounded_String ([1 .. 64 => 'd']);
   Value (R.Recovery_Operation) := To_Unbounded_String ("recovery-fixture");
   Value (R.Fence) := To_Unbounded_String ("2");
   Assert (R.Validate (Value).Kind = Success, "complete recovery fixture is syntactically valid");
   Assert (R.Request_Digest (Value) = "fb9aa5b21990cdcfeb85b88455b6b592ded95cedd784c2372eb40f7a2c281d32",
           "recovery matches the independent two-frame byte-serialization golden");
   R.Decode_Request (R.Encode_Request (Value), Loaded, Result);
   Assert (Result.Kind = Success and then Loaded = Value, "recovery retains all24 exact native binding members");
   for Field in R.Binding_Field loop
      Bad_Field (Field, "");
      Bad_Field (Field, "bad" & ASCII.LF & "field");
      Bad_Field (Field, [1 .. 4_097 => 'x']);
      Bad_Field (Field, "   ");
   end loop;
   Bad_Field (R.Fence, "0");
   Bad_Field (R.Fence, "01");
   Bad_Field (R.Fence, "+1");
   Bad_Field (R.Fence, "1_0");
   Bad_Field (R.Generation, "16#10#");
   Bad_Field (R.Generation, "18446744073709551616");
   Bad_Field (R.Preimage_SHA256, [1 .. 64 => 'A']);
   Bad_Field (R.Failure_SHA256, "not-a-digest");
   Bad_Field (R.Integration_Request_SHA256, [1 .. 64 => '0']);
   Bad_Field (R.Recovery_Operation, To_String (Value (R.Execution_Operation)));
   Bad_Field (R.Recovery_Operation, To_String (Value (R.Integration_Operation)));
   Bad_Field (R.Execution_Operation, To_String (Value (R.Integration_Operation)));
   Bad_Field (R.Recovery_Operation, "../escape");
   Bad_Field (R.Project_Directory, "relative/project");
   Bad_Field (R.Project_Directory, "/tmp/../project");
   Bad_Field (R.Project_Directory, "/tmp//project");
   Bad_Field (R.Project_Directory, "/tmp/project/");
   declare
      Encoded : constant String := R.Encode_Request (Value);
   begin
      Refuse (Replace (Encoded, """schema_version"":1", """schema_version"":2"), Incompatible_Contract);
      Refuse (Replace (Encoded, """schema_version"":1", """schema_version"":1.0"));
      Refuse (Replace (Encoded, "qualified-recovery-request-v1", "qualified-integration-request-v1"),
              Incompatible_Contract);
      Refuse (Replace (Encoded, """schema_version"":1", """schema_version"":1,""schema_version"":1"));
      Refuse (Replace (Encoded, """binding"":{", """extra"":true,""binding"":{"));
      Refuse (Replace (Encoded, """binding"":{", """binding"":{""failure_id"":""duplicate"","));
      Refuse (Replace (Encoded, """binding"":{", """binding"":{""unknown"":""extension"","));
      Refuse (Replace (Encoded, R.Request_Digest (Value), [1 .. 64 => '0']));
      Refuse (Replace (Encoded, """fence"":""2""", """fence"":2"));
      Refuse ("");
      Refuse ("null");
      Refuse ("[]");
      Refuse ("{}");
      Refuse (Encoded & "{}");
   end;
   Changed := Value;
   Changed (R.Failure_Id) := To_Unbounded_String ("failure-" & Character'Val (16#C3#) & Character'Val (16#B8#));
   R.Decode_Request (R.Encode_Request (Changed), Loaded, Result);
   Assert (Result.Kind = Success and then Loaded = Changed, "UTF-8 recovery facts lost native byte framing");
   Check_Original_Binding;
   Check_Complete_Bounds;
   Check_Decision;
   Check_Outcomes;
   Check_Contexts;
end Test_Recovery_Contracts;
