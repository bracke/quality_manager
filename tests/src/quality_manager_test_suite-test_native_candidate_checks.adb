separate (Quality_Manager_Test_Suite)
procedure Test_Native_Candidate_Checks (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package N renames Quality_Manager.Integrations.Runner;
   package V renames N.Candidate_Checks;
   package C renames Quality_Manager.Candidates;
   package Q renames Quality_Manager.Qualification;
   use Quality_Manager.Results;
   use type Q.Producer_Kind;
   use type Q.Gate_State;
   type Modes is array (Positive range <>) of Unbounded_String;
   type Legacy_Initializer is access procedure
     (Item : out N.Adapter; Executable, Working_Directory, Evidence_Executable : String);
   Initialize_Legacy : constant Legacy_Initializer := N.Initialize'Access;
   Directory : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-native-candidate-checks-");
   Program : constant String := Ada.Directories.Full_Name ("bin/qm_candidate_checks_fixture");
   Candidate : C.Evidence :=
     (Work_Id => To_Unbounded_String ("work:native-checks"), Work_Digest => To_Unbounded_String ([1 .. 64 => 'a']),
      Native =>
        (Project_Id => To_Unbounded_String ("native-project"), Task_Id => To_Unbounded_String ("TASK-001"),
         Task_Revision => To_Unbounded_String ("native-task-revision"),
         Operation_Id => To_Unbounded_String ("native-operation"),
         Source_Fingerprint => To_Unbounded_String ("original-native-source"),
         Execution_Policy => To_Unbounded_String ("native-policy"), Generation => 7,
         Workspace_Id => To_Unbounded_String ("WS-000007"), Invocation_Id => To_Unbounded_String ("INV-000007")),
      Candidate_Id => To_Unbounded_String ([1 .. 64 => 'b']),
      Manifest_Digest => To_Unbounded_String ([1 .. 64 => 'c']),
      Request_Digest => To_Unbounded_String ([1 .. 64 => 'd']),
      Candidate_Source => To_Unbounded_String ("candidate-source"),
      Assessment_Run => 2,
      Preliminary_Report => To_Unbounded_String ("preliminary-candidate-sha256-v1:" & [1 .. 64 => 'e']),
      Target_Satisfied => True, others => <>);
   Policy : constant String := Q.Policy_Binding ("quality-policy", "protection-policy");
   Runner : N.Adapter;
   Report : V.Report;
   Witness : Q.Witness;
   Result : Operation_Result;

   procedure Write (Name, Raw : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Directory & '/' & Name);
      Ada.Text_IO.Put (File, Raw);
      Ada.Text_IO.Close (File);
   end Write;

   procedure Empty (Why : String) is
      Missing : constant Q.Witness := V.Witness_Of (Report);
   begin
      Assert (V.Payload (Report) = "" and then Missing.Producer = Q.No_Producer
              and then Missing.State = Q.Missing_Evidence and then Length (Missing.Subject_Digest) = 0
              and then Length (Missing.Policy_Digest) = 0 and then Length (Missing.Evidence_Id) = 0
              and then Length (Missing.Evidence_Digest) = 0 and then Missing.Observed_At = 0
              and then Missing.Valid_Until = 0, "native refusal retained positive evidence: " & Why);
   end Empty;

   procedure Check (Mode : String; Succeeds : Boolean := False; Validity : Positive := 120) is
   begin
      Write ("mode.txt", Mode);
      V.Inspect (Runner, "/project", Candidate, "VER-000001", Policy, Report, Result, Validity);
      Assert ((Result.Kind = Success) = Succeeds, "native candidate mode " & Mode & ": " & Message (Result));
      if not Succeeds then Empty (Mode); end if;
   end Check;
begin
   Assert (Directory'Length > 0, "candidate checks use a private fixture directory");
   Write ("expected-candidate.json", C.Encode (Candidate));
   Initialize_Legacy.all (Runner, Program, Directory, Program);
   V.Inspect (Runner, "/project", Candidate, "VER-000001", Policy, Report, Result);
   Assert (Result.Kind = Not_Ready,
           "the original initializer must not promote recovery evidence to candidate evidence");
   Empty ("unconfigured adapter");
   Assert (not Ada.Directories.Exists (Directory & "/called.txt"), "unconfigured adapter invoked a producer");
   N.Initialize (Runner, Program, Directory, Candidate_Evidence_Executable => Program);
   Check ("normal", True);
   Witness := V.Witness_Of (Report);
   Assert (Witness.Producer = Q.Native_Verifier and then Witness.State = Q.Satisfied
           and then To_String (Witness.Subject_Digest) = C.Qualification_Binding (Candidate)
           and then To_String (Witness.Policy_Digest) = Policy
           and then Length (Witness.Evidence_Id) > 64
           and then To_String (Witness.Evidence_Digest) = GNAT.SHA256.Digest (V.Payload (Report))
           and then Witness.Observed_At > 0 and then Witness.Valid_Until > Witness.Observed_At
           and then Witness.Valid_Until - Witness.Observed_At <= 120,
           "native report binds exact subject, policy, whole evidence and finite producer time");
   declare
      Request : Q.Request :=
        (Candidate => Candidate, Policy_Digest => To_Unbounded_String (Policy),
         Lease_Resource => To_Unbounded_String ("project-resource"), Lease_Owner => To_Unbounded_String ("owner"),
         Lease_Generation => 1, Checked_At => Witness.Observed_At, Valid_Until => Witness.Valid_Until, others => <>);
      Decision : Q.Decision;
   begin
      Request.Gates (Q.Native) := Witness;
      Q.Evaluate (Request, Witness.Observed_At, Decision, Result);
      Assert (Result.Kind /= Success and then not Decision.Qualified and then Length (Decision.Digest) = 0,
              "native verification must not manufacture the six other independent obligations");
   end;
   Check ("normal", True);
   Assert (To_String (V.Witness_Of (Report).Evidence_Digest) = To_String (Witness.Evidence_Digest),
           "exact native replay changed immutable owner evidence");
   for Mode of Modes'[To_Unbounded_String ("wrapper-candidate_id"), To_Unbounded_String ("wrapper-verification_id"),
                To_Unbounded_String ("wrapper-operation_id"), To_Unbounded_String ("owner-candidate_id"),
                To_Unbounded_String ("owner-project_id"), To_Unbounded_String ("owner-task_id"),
                To_Unbounded_String ("owner-generation"), To_Unbounded_String ("owner-workspace_id"),
                To_Unbounded_String ("owner-invocation_id"), To_Unbounded_String ("owner-verification_id"),
                To_Unbounded_String ("owner-candidate_descriptor_sha256"),
                To_Unbounded_String ("owner-verification_sha256"), To_Unbounded_String ("owner-checked_source_sha256"),
                To_Unbounded_String ("owner-contract"), To_Unbounded_String ("owner-scope"),
                To_Unbounded_String ("owner-version"), To_Unbounded_String ("owner-extra"),
                To_Unbounded_String ("owner-duplicate"), To_Unbounded_String ("profile-empty"),
                To_Unbounded_String ("workspace-empty"), To_Unbounded_String ("logs-empty"),
                To_Unbounded_String ("log-empty-id"), To_Unbounded_String ("log-hash"),
                To_Unbounded_String ("log-extra"), To_Unbounded_String ("receipt-hash"),
                To_Unbounded_String ("receipt-empty"), To_Unbounded_String ("operation-kind"),
                To_Unbounded_String ("operation-operation_id"), To_Unbounded_String ("operation-project_identity"),
                To_Unbounded_String ("operation-task_id"), To_Unbounded_String ("operation-task_revision"),
                To_Unbounded_String ("operation-source_fingerprint"),
                To_Unbounded_String ("operation-execution_policy"),
                To_Unbounded_String ("operation-execution_generation"), To_Unbounded_String ("operation-workspace_id"),
                To_Unbounded_String ("operation-state"), To_Unbounded_String ("operation-version"),
                To_Unbounded_String ("negative"), To_Unbounded_String ("malformed"), To_Unbounded_String ("empty"),
                To_Unbounded_String ("extra"), To_Unbounded_String ("version")]
   loop
      Check (To_String (Mode));
   end loop;
   Check ("slow", Validity => 1);
   Assert (Result.Kind = Stale_Evidence, "expired native producer observation was accepted");
   Ada.Directories.Delete_File (Directory & "/called.txt");
   Check ("normal", Validity => 301);
   Assert (Result.Kind = Invalid_Request and then not Ada.Directories.Exists (Directory & "/called.txt"),
           "unbounded native validity invoked a producer");
   V.Inspect (Runner, "/project", Candidate, "", Policy, Report, Result);
   Assert (Result.Kind = Invalid_Request, "empty explicit verification identity was accepted");
   Empty ("empty verification");
   V.Inspect (Runner, "", Candidate, "VER-000001", Policy, Report, Result);
   Assert (Result.Kind = Invalid_Request, "empty project identity was accepted");
   Empty ("empty project");
   V.Inspect (Runner, "/project", Candidate, "VER-000001", "bad-policy", Report, Result);
   Assert (Result.Kind = Invalid_Request, "malformed policy was accepted");
   Empty ("malformed policy");
   V.Inspect (Runner, "/project", Candidate, "bad" & ASCII.LF, Policy, Report, Result);
   Assert (Result.Kind = Invalid_Request, "control bytes in a verification identity invoked a producer");
   Empty ("verification control byte");
   V.Inspect (Runner, "/project" & ASCII.NUL, Candidate, "VER-000001", Policy, Report, Result);
   Assert (Result.Kind = Invalid_Request, "a NUL in a project directory invoked a producer");
   Empty ("project NUL");
   V.Inspect (Runner, [1 .. 4_097 => 'a'], Candidate, "VER-000001", Policy, Report, Result);
   Assert (Result.Kind = Invalid_Request, "an oversized project directory invoked a producer");
   Empty ("oversized project");
   V.Inspect (Runner, "/project", Candidate, [1 .. 129 => 'a'], Policy, Report, Result);
   Assert (Result.Kind = Invalid_Request, "an oversized verification identity invoked a producer");
   Empty ("oversized verification");
   Candidate.Version := 2;
   V.Inspect (Runner, "/project", Candidate, "VER-000001", Policy, Report, Result);
   Assert (Result.Kind = Incompatible_Contract, "unsupported candidate contract invoked a producer");
   Empty ("candidate version");
   Assert (not Ada.Directories.Exists (Directory & "/called.txt"), "invalid inputs invoked the native producer");
   Ada.Directories.Delete_Tree (Directory);
end Test_Native_Candidate_Checks;
