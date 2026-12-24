with QM_Storage_Faults;

separate (Quality_Manager_Test_Suite)
procedure Test_Durable_Assessments (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package O renames Quality_Manager.Integrations.Quality.Operations;
   use type O.Operation_State;
   Temp : constant String := Hostkit.Fs.Create_Temporary_Directory ("qm-durable-assessments-");
   Tool : constant String := Ada.Directories.Full_Name ("bin/qm_adapter_fixture");
   Quality : Quality_Manager.Integrations.Quality.Adapter;
   Result : Quality_Manager.Results.Operation_Result;
   Bound : O.Binding;
   Value : O.Snapshot;
   Store : Quality_Manager.Storage.Store;
   Blob : Unbounded_String;
   Request_JSON : constant String :=
     "{""schema_version"":1,""contract"":""assessment-operation-v1""," &
     """kind"":""assessment-operation-request"",""request"":{""version"":1," &
     """operation"":""test:1"",""database_identity"":""database-1"",""project_id"":7," &
     """project_path"":""/project"",""scope"":""registered"",""scope_identity"":""""," &
     """candidate_manifest_sha256"":"""",""source_fingerprint"":""source"",""policy_fingerprint"":"" 12""," &
     """toolchain_fingerprint"":""toolchain"",""dependency_fingerprint"":""deps""," &
     """profile_fingerprint"":""profile"",""attempt_identity"":""attempt""}}";

   procedure Write (Name, Text : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Temp & "/" & Name);
      Ada.Text_IO.Put (File, Text);
      Ada.Text_IO.Close (File);
   end Write;

   procedure Remove (Name : String) is
   begin
      if Ada.Directories.Exists (Temp & "/" & Name) then Ada.Directories.Delete_File (Temp & "/" & Name); end if;
   end Remove;

   function Replace (Text, From, Into : String) return String is
      First : constant Natural := Ada.Strings.Fixed.Index (Text, From);
   begin
      Assert (First > 0, "mutation target exists: " & From);
      return Text (Text'First .. First - 1) & Into & Text (First + From'Length .. Text'Last);
   end Replace;

   procedure Refuse_Request (Text : String) is
      Rejected : O.Binding;
   begin
      O.Decode_Request (Text, Rejected, Result);
      Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract and then O.Encoded (Rejected) = "",
              "malformed request must not become an immutable binding");
   end Refuse_Request;

   function Receipt (State : String; Command : String := "status"; Fence : String := "1") return String is
      Doc : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
      Terminal : constant Boolean := State in "completed" | "failed" | "cancelled";
      Leased : constant Boolean := State in "running" | "recovering";
   begin
      Jsonlib.Parsers.Parse (Request_JSON, Doc, Error);
      return "{""schema_version"":1,""contract"":""assessment-operation-v1""," &
        """kind"":""assessment-operation"",""command"":""" & Command & """," &
        """operation"":""test:1"",""found"":true,""classification"":""" &
        (if Leased then "in_progress" else State) & """,""request"":" &
        Jsonlib.Serializers.To_String (Doc, Doc.Member (Doc.Root, "request")) &
        ",""request_sha256"":""" & O.Digest (Bound) & """,""run_id"":2,""state"":""" & State & """," &
        """terminal"":" & (if Terminal then "true" else "false") & ",""fence"":""" & Fence & """," &
        """worker"":""" & (if Leased then "worker:1" else "") & """,""lease_expires_at_ms"":""" &
        (if Leased then "18446744073709551615" else "0") & """}";
   end Receipt;

   procedure Refuse_Receipt (Text : String; Command : String := "status") is
   begin
      O.Decode_Receipt (Text, Command, Bound, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract and then Value.Run = 0,
              "incomplete, unknown or mismatched receipt must not expose assessment evidence");
   end Refuse_Receipt;

   procedure Check_Codec is
      Project : constant Quality_Manager.Identities.Project_Key :=
        (To_Unbounded_String ("database-1"), 7, To_Unbounded_String ("/project"));
      Paths : constant array (Positive range 1 .. 5) of Unbounded_String :=
        [To_Unbounded_String ("relative"), To_Unbounded_String ("/project/"),
         To_Unbounded_String ("/project//a"), To_Unbounded_String ("/project/./a"),
         To_Unbounded_String ("/project/../a")];
      States : constant array (Positive range 1 .. 7) of Unbounded_String :=
        [To_Unbounded_String ("prepared"), To_Unbounded_String ("running"),
         To_Unbounded_String ("interrupted"), To_Unbounded_String ("recovering"),
         To_Unbounded_String ("completed"), To_Unbounded_String ("failed"), To_Unbounded_String ("cancelled")];
   begin
      O.Decode_Request (Request_JSON, Bound, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "complete producer request decoded");
      Assert (O.Matches (Bound, Project, "test:1", "attempt", "source", " 12", "toolchain"),
              "opaque owner policy bytes retain their leading blank");
      Assert (not O.Matches (Bound, Project, "test:1", "attempt", "source", "12", "toolchain"),
              "trimming policy bytes changes the immutable request");
      Refuse_Request (""); Refuse_Request ("[]"); Refuse_Request ("{");
      Refuse_Request ([1 .. 16_385 => ' ']);
      Refuse_Request (Replace (Request_JSON, "{", "{""extra"":1,"));
      Refuse_Request (Replace (Request_JSON, """version"":1", """version"":1,""extra"":1"));
      Refuse_Request (Replace (Request_JSON, """schema_version"":1", """schema_version"":2"));
      Refuse_Request (Replace (Request_JSON, "assessment-operation-v1", "assessment-operation-v9"));
      Refuse_Request (Replace (Request_JSON, "assessment-operation-request", "assessment-result"));
      Refuse_Request (Replace (Request_JSON, """version"":1", """version"":2"));
      Refuse_Request (Replace (Request_JSON, """version"":1", """version"":1,""version"":1"));
      Refuse_Request (Replace (Request_JSON, """project_id"":7", """project_id"":0"));
      Refuse_Request (Replace (Request_JSON, """project_id"":7", """project_id"":7.0"));
      Refuse_Request (Replace (Request_JSON, """project_id"":7", """project_id"":""7"""));
      Refuse_Request (Replace (Request_JSON, "test:1", "bad caller"));
      Refuse_Request (Replace (Request_JSON, "registered", "candidate"));
      Refuse_Request (Replace (Request_JSON, """scope_identity"":""""", """scope_identity"":""other"""));
      for Path of Paths
      loop Refuse_Request (Replace (Request_JSON, "/project", To_String (Path))); end loop;
      Refuse_Request (Replace (Request_JSON, """source""", """"""));
      Refuse_Request (Replace (Request_JSON, "toolchain""", "toolchain-unavailable"""));
      Refuse_Request (Replace (Request_JSON, " 12", " 01"));
      Refuse_Request (Replace (Request_JSON, " 12", " 18446744073709551616"));
      for State of States
      loop
         O.Decode_Receipt
           (Receipt (To_String (State), Fence => (if To_String (State) = "prepared" then "0"
                                                else "18446744073709551615")), "status", Bound, Value, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success and then Value.Run = 2,
                 "complete lifecycle evidence accepted: " & To_String (State));
      end loop;
      Refuse_Receipt (Receipt ("unknown"));
      Refuse_Receipt (Receipt ("completed"), "unknown");
      Refuse_Receipt (Receipt ("prepared"));
      Refuse_Receipt (Receipt ("completed", Fence => "0"));
      Refuse_Receipt (Receipt ("completed", Fence => "01"));
      Refuse_Receipt (Receipt ("completed", Fence => "-1"));
      Refuse_Receipt (Receipt ("completed", Fence => "18446744073709551616"));
      Refuse_Receipt (Replace (Receipt ("completed"), """terminal"":true", """terminal"":false"));
      Refuse_Receipt (Replace (Receipt ("completed"), """run_id"":2", """run_id"":0"));
      Refuse_Receipt (Replace (Receipt ("completed"), """worker"":""""", """worker"":""other"""));
      Refuse_Receipt (Replace (Receipt ("running"), "worker:1", ""));
      Refuse_Receipt (Replace (Receipt ("completed"), "test:1", "other:1"));
      Refuse_Receipt (Replace (Receipt ("completed"), O.Digest (Bound), [1 .. 64 => 'a']));
   end Check_Codec;

   procedure Override (Text : String; Code : Natural) is
   begin
      Write ("qm_operation_reply.json", Text);
      Write ("qm_operation_exit.txt", Natural'Image (Code));
   end Override;

   procedure Check_Transport is
      Empty : O.Binding;
      Producer : O.Binding;
   begin
      Quality_Manager.Integrations.Quality.Initialize (Quality, Tool, Temp & "/quality.db", Temp, "policy.toml");
      O.Capabilities (Quality, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "six-action producer capabilities accepted");
      O.Bind_Request (Quality, 7, "test:transport", "attempt", "ci", Producer, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "owner derives complete opaque bindings");
      O.Lookup (Quality, Empty, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "absence is not an implicit request");
      O.Lookup (Quality, Producer, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Value.State = O.Absent_State,
              "lookup absence is explicit and allocates no work");
      O.Execute (Quality, Producer, "bad worker", "ci", False, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "invalid worker never executes");
      declare
         Limited_Quality : Quality_Manager.Integrations.Quality.Adapter;
      begin
         Quality_Manager.Integrations.Quality.Initialize
           (Limited_Quality, Tool, Temp & "/quality.db", Temp, "policy.toml", Assessment_Timeout_Seconds => 1);
         Write ("qm_operation_delay.fixture", "delay");
         for Recover in Boolean loop
            O.Execute (Limited_Quality, Producer, "worker", "ci", Recover, Value, Result);
            Assert (Result.Kind = Quality_Manager.Results.Temporarily_Unavailable and then
                    Quality_Manager.Results.Message (Result) = "process deadline exceeded",
                    "assessment start and recovery respect the configured process deadline");
         end loop;
         Remove ("qm_operation_delay.fixture");
      end;
      O.Execute (Quality, Producer, "worker", "ci", False, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Value.State = O.Completed_State,
              "start adopts producer completion independently of compliance");
      O.Execute (Quality, Producer, "worker", "ci", True, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Value.Run = 2, "recovery retains its run");
      Write ("qm_operation_busy.fixture", "busy");
      O.Lookup (Quality, Producer, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Temporarily_Unavailable, "live producer ownership remains busy");
      O.Execute (Quality, Producer, "worker", "ci", True, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Temporarily_Unavailable,
              "busy recovery is not a malformed receipt");
      Remove ("qm_operation_busy.fixture");
      Override ("{", 0);
      O.Capabilities (Quality, Result);
      Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract, "malformed capabilities are refused");
      Override (Receipt ("failed", "start"), 3);
      O.Execute (Quality, Bound, "worker", "", False, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Execution_Error and then Value.State = O.Failed_State,
              "exit three with failed evidence is an explicit producer failure");
      Override (Receipt ("completed", "start"), 3);
      O.Execute (Quality, Bound, "worker", "", False, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract,
              "exit and lifecycle disagreement is refused");
      Override (Receipt ("failed", "start"), 0);
      O.Execute (Quality, Bound, "worker", "", False, Value, Result);
      Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract, "failed execution cannot have success exit");
      Remove ("qm_operation_reply.json"); Remove ("qm_operation_exit.txt");
   end Check_Transport;

   procedure Check_Blobs is
      Content : constant String := [1 .. 16_384 => 'a'];
      Saved : Unbounded_String;
      Loaded : Quality_Manager.Storage.Stored_Entity;
   begin
      Quality_Manager.Storage.Open (Store, Temp & "/coordinator.db", True, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "binding store created");
      Quality_Manager.Storage.Prepare_Operation
        (Store, 1, "binding-test", "intent", "pending", Result,
         Request_Binding => Content, Request_Context => "context");
      Assert (Result.Kind = Quality_Manager.Results.Success, "maximum request and context commit atomically");
      Quality_Manager.Storage.Read_Operation_Binding
        (Store, 1, Quality_Manager.Storage.Producer_Request, Blob, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then To_String (Blob) = Content,
              "bounded chunks reassemble every original byte");
      Quality_Manager.Storage.Close (Store, Result);
      Quality_Manager.Storage.Open (Store, Temp & "/coordinator.db", True, Result);
      Quality_Manager.Storage.Read_Operation_Binding
        (Store, 1, Quality_Manager.Storage.Caller_Context, Blob, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then To_String (Blob) = "context",
              "atomic caller context survives reopen");
      Quality_Manager.Storage.Prepare_Operation
        (Store, 1, "binding-test", "intent", "pending", Result,
         Request_Binding => Content, Request_Context => "context");
      Assert (Result.Kind = Quality_Manager.Results.Success, "exact preparation replay preserves chunks");
      Quality_Manager.Storage.Prepare_Operation
        (Store, 1, "binding-test", "intent", "pending", Result, Request_Binding => "different");
      Assert (Result.Kind = Quality_Manager.Results.Integrity_Error, "conflicting request cannot overwrite chunks");
      Quality_Manager.Storage.Prepare_Operation
        (Store, 2, "binding-test", "intent", "pending", Result, Request_Binding => [1 .. 16_385 => 'a']);
      Assert (Result.Kind = Quality_Manager.Results.Invalid_Request, "oversized request cannot prepare an intent");
      Quality_Manager.Storage.Read_Operation_Binding
        (Store, 2, Quality_Manager.Storage.Producer_Request, Blob, Result);
      Assert (Result.Kind = Quality_Manager.Results.Not_Found, "rejected preparation has no durable allocation");
      Quality_Manager.Storage.Read_Operation_Binding
        (Store, 1, Quality_Manager.Storage.Producer_Request, Blob, Result);
      Assert (To_String (Blob) = Content, "unrelated binding bytes remain unchanged on refusal");
      Quality_Manager.Storage.Close (Store, Result);
      Saved := To_Unbounded_String (QM_Storage_Faults.Replace
        (Temp & "/coordinator.db", "journal:1:request_binding:1", 4, "zz"));
      Quality_Manager.Storage.Open (Store, Temp & "/coordinator.db", True, Result);
      Quality_Manager.Storage.Read_Operation_Binding
        (Store, 1, Quality_Manager.Storage.Producer_Request, Blob, Result);
      Assert (Result.Kind = Quality_Manager.Results.Integrity_Error and then Length (Blob) = 0,
              "changed chunk bytes never become partial successful evidence");
      Quality_Manager.Storage.Close (Store, Result);
      declare
         Ignored : constant String := QM_Storage_Faults.Replace
           (Temp & "/coordinator.db", "journal:1:request_binding:1", 4, To_String (Saved));
         pragma Unreferenced (Ignored);
      begin null; end;
      QM_Storage_Faults.Inject_Chunk (Temp & "/coordinator.db", "journal:4:request_binding:2");
      Quality_Manager.Storage.Open (Store, Temp & "/coordinator.db", True, Result);
      Quality_Manager.Storage.Prepare_Operation
        (Store, 4, "binding-test", "intent", "pending", Result, Request_Binding => [1 .. 512 => 'b']);
      Assert (Result.Kind /= Quality_Manager.Results.Success, "mid-binding insert fault refuses preparation");
      Quality_Manager.Storage.Read (Store, "journal:4", Loaded, Result);
      Assert (Result.Kind = Quality_Manager.Results.Not_Found, "failed chunk publication rolls back its intent");
      Quality_Manager.Storage.Read (Store, "journal:4:request_binding:1", Loaded, Result);
      Assert (Result.Kind = Quality_Manager.Results.Not_Found, "failed publication rolls back earlier chunks");
      Quality_Manager.Storage.Read_Operation_Binding
        (Store, 1, Quality_Manager.Storage.Producer_Request, Blob, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then To_String (Blob) = Content,
              "an unrelated request survives publication rollback byte-for-byte");
      Quality_Manager.Storage.Close (Store, Result);
      QM_Storage_Faults.Delete (Temp & "/coordinator.db", "journal:1:request_binding:64");
      Quality_Manager.Storage.Open (Store, Temp & "/coordinator.db", True, Result);
      Quality_Manager.Storage.Read_Operation_Binding
        (Store, 1, Quality_Manager.Storage.Producer_Request, Blob, Result);
      Assert (Result.Kind = Quality_Manager.Results.Integrity_Error and then Length (Blob) = 0,
              "a missing tail chunk never becomes complete request evidence");
      Quality_Manager.Storage.Close (Store, Result);
   end Check_Blobs;

   procedure Check_Migration is
      Identity : Unbounded_String;
      Saved : Unbounded_String;
   begin
      Quality_Manager.Storage.Open (Store, Temp & "/migration.db", True, Result);
      Identity := To_Unbounded_String (Quality_Manager.Storage.Identity (Store));
      Quality_Manager.Storage.Prepare_Operation (Store, 10, "legacy", "intent", "pending", Result);
      Quality_Manager.Storage.Close (Store, Result);
      Saved := To_Unbounded_String
        (QM_Storage_Faults.Replace (Temp & "/migration.db", "metadata:schema", 3, "1"));
      Assert (To_String (Saved) = "3", "fixture starts from the actual current schema");
      Quality_Manager.Storage.Open (Store, Temp & "/migration.db", True, Result);
      Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract
              and then not Quality_Manager.Storage.Is_Open (Store), "ordinary open cannot implicitly migrate");
      Quality_Manager.Storage.Open (Store, Temp & "/migration.db", False, Result, Upgrade_Schema => True);
      Assert (Result.Kind = Quality_Manager.Results.Authorization_Required, "read-only migration is refused");
      Assert (QM_Storage_Faults.Read (Temp & "/migration.db", "metadata:schema", 3) = "1",
              "refused migrations preserve the old schema marker");
      Quality_Manager.Storage.Open (Store, Temp & "/migration.db", True, Result, Upgrade_Schema => True);
      Assert (Result.Kind = Quality_Manager.Results.Success
              and then Quality_Manager.Storage.Identity (Store) = To_String (Identity),
              "explicit migration retains installation and operation identities");
      Quality_Manager.Storage.Close (Store, Result);
      Assert (QM_Storage_Faults.Read (Temp & "/migration.db", "metadata:schema", 3) = "3",
              "the complete migration publishes schema three");
      Saved := To_Unbounded_String
        (QM_Storage_Faults.Replace (Temp & "/migration.db", "metadata:schema", 3, "1"));
      Assert (To_String (Saved) = "3", "corrupt legacy fixture starts from schema three");
      Saved := To_Unbounded_String
        (QM_Storage_Faults.Replace (Temp & "/migration.db", "journal:10", 3, "UNKNOWN"));
      Assert (To_String (Saved) = "PREPARED", "legacy journal begins in a supported state");
      Quality_Manager.Storage.Open (Store, Temp & "/migration.db", True, Result, Upgrade_Schema => True);
      Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract, "invalid legacy history blocks migration");
      Assert (QM_Storage_Faults.Read (Temp & "/migration.db", "metadata:schema", 3) = "1",
              "failed migration rolls back its schema marker");
      declare
         Restored : constant String := QM_Storage_Faults.Replace
           (Temp & "/migration.db", "journal:10", 3, To_String (Saved));
         Marker : constant String := QM_Storage_Faults.Replace (Temp & "/migration.db", "metadata:schema", 3, "3");
         Binding : constant String (1 .. 700) := [others => 'a'];
         Read_Back : Unbounded_String;
      begin
         Assert (Restored = "UNKNOWN" and then Marker = "1", "legacy fault injection is exactly restored");
         Quality_Manager.Storage.Open (Store, Temp & "/migration.db", True, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "schema two fixture begins from a valid store");
         Quality_Manager.Storage.Prepare_Operation
           (Store, 11, "assessment", "immutable legacy intent", "assessment:11", Result, Request_Binding => Binding);
         Assert (Result.Kind = Quality_Manager.Results.Success, "legacy schema two fixture includes request chunks");
         Quality_Manager.Storage.Close (Store, Result);
         Saved := To_Unbounded_String
           (QM_Storage_Faults.Replace (Temp & "/migration.db", "metadata:schema", 3, "2"));
         Assert (To_String (Saved) = "3", "schema two fixture has the current physical representation");
         Quality_Manager.Storage.Open (Store, Temp & "/migration.db", True, Result);
         Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract, "schema two cannot open implicitly");
         Quality_Manager.Storage.Open (Store, Temp & "/migration.db", False, Result, Upgrade_Schema => True);
         Assert (Result.Kind = Quality_Manager.Results.Authorization_Required, "schema two migration requires writes");
         Quality_Manager.Storage.Open (Store, Temp & "/migration.db", True, Result, Upgrade_Schema => True);
         Assert (Result.Kind = Quality_Manager.Results.Success
                 and then Quality_Manager.Storage.Identity (Store) = To_String (Identity),
                 "schema two upgrade preserves identity and immutable request chunks");
         Quality_Manager.Storage.Read_Operation_Binding
           (Store, 11, Quality_Manager.Storage.Producer_Request, Read_Back, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success and then To_String (Read_Back) = Binding,
                 "original request bytes remain exactly readable after schema two migration");
         Quality_Manager.Storage.Close (Store, Result);
         Assert (QM_Storage_Faults.Read (Temp & "/migration.db", "metadata:schema", 3) = "3",
                 "schema two migration publishes schema three only after validating legacy rows");
      end;
   end Check_Migration;

   procedure Check_Journal_Recovery is
      Project : constant Quality_Manager.Identities.Project_Key :=
        (To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000"), 7, To_Unbounded_String ("/project"));
      Request : Quality_Manager.Verification.Assessment_Request :=
        (Operation => 21, Work_Id => To_Unbounded_String ("work:durable"), Project => Project,
         Project_Selector => To_Unbounded_String ("7"), Profile => To_Unbounded_String ("ci"),
         Candidate_Source => To_Unbounded_String ("candidate-source"),
         Policy_Fingerprint => To_Unbounded_String ("policy"),
         Toolchain_Fingerprint => To_Unbounded_String ("toolchain"));
      Restored : Quality_Manager.Verification.Assessment_Request;
      Evidence : Quality_Manager.Verification.Assessment_Evidence;
      Loaded : Quality_Manager.Storage.Stored_Entity;
      Previous_Fence : constant Quality_Manager.Integrations.Processes.Cancellation_Check :=
        Quality_Manager.Integrations.Processes.Current_Fence;

      function Prepared_Fence return Boolean is
         Journal : Quality_Manager.Storage.Stored_Entity;
         Status : Quality_Manager.Results.Operation_Result;
      begin
         Quality_Manager.Storage.Read (Store, "journal:21", Journal, Status);
         return Status.Kind /= Quality_Manager.Results.Success or else To_String (Journal.State) /= "PREPARED";
      end Prepared_Fence;
   begin
      Quality_Manager.Storage.Open (Store, Temp & "/recovery.db", True, Result);
      Quality_Manager.Integrations.Processes.Set_Fence (Prepared_Fence'Unrestricted_Access);
      Quality_Manager.Verification.Establish_Assessment (Store, Quality, Request, Evidence, Result);
      Quality_Manager.Integrations.Processes.Set_Fence (Previous_Fence);
      Assert (Result.Kind = Quality_Manager.Results.Interrupted, "ownership loss stops after atomic preparation");
      Quality_Manager.Storage.Read (Store, "journal:21", Loaded, Result);
      Assert (To_String (Loaded.State) = "PREPARED", "pre-invocation cancellation retains a prepared journal");
      Quality_Manager.Storage.Close (Store, Result);
      Quality_Manager.Storage.Open (Store, Temp & "/recovery.db", True, Result);
      Quality_Manager.Verification.Read_Assessment_Request (Store, 21, Restored, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Restored.Work_Id = Request.Work_Id
              and then Restored.Profile = Request.Profile, "reopen restores the original logical attempt context");
      Write ("qm_forbid_binding.fixture", "no fresh request");
      Quality_Manager.Verification.Establish_Assessment (Store, Quality, Restored, Evidence, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Evidence.Assessment_Id = 2,
              "prepared recovery executes the persisted request without rebinding");
      Quality_Manager.Verification.Establish_Assessment (Store, Quality, Restored, Evidence, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Evidence.Assessment_Id = 2,
              "committed replay adopts the original assessment");
      Remove ("qm_forbid_binding.fixture");
      Request.Operation := 22;
      Write ("qm_operation_response_lost.fixture", "lose committed response");
      Quality_Manager.Verification.Establish_Assessment (Store, Quality, Request, Evidence, Result);
      Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract,
              "a lost response cannot be certified as successful assessment evidence: " & Result.Kind'Image & " " &
              Quality_Manager.Results.Message (Result));
      Quality_Manager.Storage.Read (Store, "journal:22", Loaded, Result);
      Assert (To_String (Loaded.State) = "INVOKING", "ambiguous delivery retains a recoverable original intent");
      Remove ("qm_operation_response_lost.fixture");
      Write ("qm_forbid_binding.fixture", "no fresh request");
      Quality_Manager.Storage.Advance_Operation
        (Store, 22, Quality_Manager.Journal.Invoking, Quality_Manager.Journal.Reconciling,
         "assessment:2", "receipt adopted before process interruption", Result);
      Quality_Manager.Storage.Close (Store, Result);
      Quality_Manager.Storage.Open (Store, Temp & "/recovery.db", True, Result);
      Quality_Manager.Verification.Establish_Assessment (Store, Quality, Request, Evidence, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Evidence.Assessment_Id = 2,
              "reconciling recovery validates the existing producer receipt and commits the same run");
      Request.Candidate_Source := To_Unbounded_String ("another-source");
      Quality_Manager.Verification.Establish_Assessment (Store, Quality, Request, Evidence, Result);
      Assert (Result.Kind = Quality_Manager.Results.Integrity_Error and then Evidence.Assessment_Id = 0,
              "operation identity reuse cannot replace an immutable source binding");
      Remove ("qm_forbid_binding.fixture");
      declare
         package S renames Quality_Manager.Storage;
         use type Interfaces.Unsigned_64;
         Id : constant String := "work:supervised";
         Start : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
           (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
         Lease : aliased S.Assessment_Lease := (To_Unbounded_String ("supervised"), 0, 900);
      begin
         S.Records.Save (Store, S.Schema.Project'(Key => Project, others => <>), Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "create reserved project");
         S.Records.Save (Store, S.Schema.Work_Item'
           (Work_Id => To_Unbounded_String (Id), Project => Project, Origin => Quality_Manager.Model.Maintenance,
            Global_Remediation => To_Unbounded_String ("assessment:durable"), State => Quality_Manager.Model.Executing,
            Finding_Identities => To_Unbounded_String ("__assessment__"), others => <>), Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "create reserved work");
         S.Acquire_Exclusive_Lease
           (Store, "active-coordinator", "supervised", Start, Start + 900, Lease.Generation, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "create supervised lease");
         Request := Restored;
         Request.Operation := Quality_Manager.Identities.Operation_Identity ("maintenance-assessment", Id);
         Request.Work_Id := To_Unbounded_String (Id);
         Quality_Manager.Verification.Establish_Assessment (Store, Quality, Request, Evidence, Result, Lease'Access);
         Assert (Result.Kind = Quality_Manager.Results.Success and then Lease.Generation > 1
                 and then Evidence.Assessment_Id = 2,
                 "reserved assessment must adopt its receipt with a new fence " & Quality_Manager.Results.Message (Result));
         S.Release_Lease (Store, "active-coordinator", "supervised", Lease.Generation, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "release supervised lease");
      end;
      Quality_Manager.Storage.Close (Store, Result);
   exception
      when others =>  --  AQ: audited exception boundary
         Quality_Manager.Integrations.Processes.Set_Fence (Previous_Fence);
         raise;
   end Check_Journal_Recovery;

   procedure Check_Maintenance_Recovery is
      Runtime : aliased Quality_Manager.Storage.Store;
      Queue : aliased Quality_Manager.Scheduler.Scheduler_Type;
      Context : Quality_Manager.Maintenance.Context;
      Planner : Quality_Manager.Integrations.Improve.Adapter;
      Runner : Quality_Manager.Integrations.Runner.Adapter;
      Cycles, Work : Quality_Manager.Storage.Entity_Vectors.Vector;
      Original_Work : Unbounded_String;
   begin
      Quality_Manager.Storage.Open (Runtime, Temp & "/maintenance.db", True, Result);
      Quality_Manager.Scheduler.Initialize (Queue);
      Quality_Manager.Scheduler.Configure (Queue, Runtime'Unchecked_Access, 1, 1);
      Quality_Manager.Integrations.Improve.Initialize (Planner, Tool, "improve.toml", "quality.db", "improve.db");
      Quality_Manager.Integrations.Runner.Initialize (Runner, Tool);
      Quality_Manager.Maintenance.Initialize
        (Context, Runtime'Unchecked_Access, Queue'Unchecked_Access, Quality, Planner, Runner);
      Write ("qm_operation_busy.fixture", "defer producer ownership");
      Quality_Manager.Maintenance.Run_Cycle (Context, "7", False, Result);
      Assert (Result.Kind = Quality_Manager.Results.Temporarily_Unavailable,
              "busy maintenance leaves its original operation pending");
      Quality_Manager.Storage.List (Runtime, Quality_Manager.Storage.Work_Item_Record, Work, 10, Result);
      Assert (Natural (Work.Length) = 1 and then To_String (Work.First_Element.State) = "EXECUTING",
              "live ownership does not escalate the original work or allocate a replacement");
      Original_Work := Work.First_Element.Entity_Key;
      Quality_Manager.Storage.Close (Runtime, Result);
      Quality_Manager.Storage.Open (Runtime, Temp & "/maintenance.db", True, Result);
      Quality_Manager.Scheduler.Initialize (Queue);
      Quality_Manager.Scheduler.Configure (Queue, Runtime'Unchecked_Access, 1, 1);
      Quality_Manager.Maintenance.Initialize
        (Context, Runtime'Unchecked_Access, Queue'Unchecked_Access, Quality, Planner, Runner);
      Remove ("qm_operation_busy.fixture");
      Write ("qm_forbid_binding.fixture", "never replace the persisted request");
      Quality_Manager.Maintenance.Run_Cycle (Context, "7", False, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "restart reconciles the original maintenance work: " &
              Quality_Manager.Results.Message (Result));
      Quality_Manager.Storage.List (Runtime, Quality_Manager.Storage.Work_Item_Record, Work, 10, Result);
      Assert (Natural (Work.Length) = 1 and then Work.First_Element.Entity_Key = Original_Work
              and then To_String (Work.First_Element.State) = "VERIFIED", "restart completes the same work identity");
      Quality_Manager.Storage.List (Runtime, Quality_Manager.Storage.Cycle_Record, Cycles, 10, Result);
      Assert (Natural (Cycles.Length) = 1 and then Cycles.First_Element.Terminal,
              "restart cannot allocate a replacement cycle while its assessment is pending");
      Remove ("qm_forbid_binding.fixture");
      Quality_Manager.Storage.Close (Runtime, Result);
   end Check_Maintenance_Recovery;
begin
   Assert (Temp /= "", "private durable-assessment test workspace created");
   Check_Codec;
   Check_Transport;
   Check_Blobs;
   Check_Migration;
   Check_Journal_Recovery;
   Check_Maintenance_Recovery;
   Ada.Directories.Delete_Tree (Temp);
exception
   when others =>  --  AQ: audited exception boundary
      Quality_Manager.Storage.Close (Store, Result);
      if Ada.Directories.Exists (Temp) then Ada.Directories.Delete_Tree (Temp); end if;
      raise;
end Test_Durable_Assessments;
