separate (Quality_Manager_Test_Suite)
procedure Test_Integration_Authority (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package S renames Quality_Manager.Storage;
   package C renames Quality_Manager.Integration_Contracts;
   package Contexts renames Quality_Manager.Integration_Contexts;
   package R renames Quality_Manager.Protection;
   package Q renames Quality_Manager.Qualification;
   use Quality_Manager.Model;
   use Quality_Manager.Policies;
   use Quality_Manager.Results;
   Store : S.Store;
   Path : constant String := "/tmp/quality-manager-integration-authority.database";
   Request_Path : constant String := "/tmp/quality-manager-integration-authority-request.json";
   Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
   Result : Operation_Result;
   Context, Changed, Loaded : Contexts.Context;
   Work : S.Schema.Work_Item;
   Mapping : S.Schema.Dispatch;
   Candidate : Quality_Manager.Candidates.Evidence;
   Row : S.Stored_Entity;
   Approval : S.Schema.Approval;
   Protection : R.Decision;
   Packet : Q.Request;
   Reply, Original, Payload, Id : Unbounded_String;
   Fence : Interfaces.Unsigned_64 := 0;
   Generation : Interfaces.Unsigned_64 := 1;

   function Digest (Label : String) return Unbounded_String is
     (To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
       ([Quality_Manager.Identities.Text_Value (Label)])));

   procedure Check (Label : String; Expected : Result_Kind := Success) is
   begin
      Assert (Result.Kind = Expected, Label & ": " & Result.Kind'Image & " " & Message (Result));
   end Check;

   procedure Advance (From, Target : Work_State) is
   begin
      S.Advance_Candidate (Store, Candidate, From, Target, Generation, "authority-owner", Fence, Now,
                           "explicitly simulated owner observations for authority component tests", Result);
      Check ("authority fixture " & Target'Image);
      Generation := Generation + 1;
   end Advance;

   procedure Save_Approval (Name, Action, Content : String) is
   begin
      Approval :=
        (Approval_Id => To_Unbounded_String (Name), Project => Work.Project,
         Plan_Id => Work.Improve_Plan_Id, Plan_Revision => 1, Content_Digest => To_Unbounded_String (Content),
         Authorized_Action => To_Unbounded_String (Action), Policy_Digest => Work.Effective_Policy_Digest,
         Approver => To_Unbounded_String ("operator:authority-component-fixture"),
         Created_At => Now, Expires_At => Now + 600);
      S.Records.Save (Store, Approval, Result);
      Check ("persist exact operator fixture grant");
   end Save_Approval;

   procedure Prepare (Value : Contexts.Context; Expected : Result_Kind := Success) is
   begin
      S.Prepare_Qualified_Integration (Store, Contexts.Encode (Value), Now, Result);
      Check ("prepare independent context", Expected);
   end Prepare;

   procedure Authorize (At_Time : Interfaces.Unsigned_64 := Now; Expected : Result_Kind := Success) is
   begin
      S.Authorize_Qualified_Integration (Store, C.Encode_Request (Context.Native), At_Time, Reply, Result);
      Check ("consume independent authority", Expected);
      Assert ((Length (Reply) > 0) = (Expected = Success), "authority refuses without leaking a reply");
   end Authorize;
   procedure Test_Qualified_Dispatch is separate;
   procedure Test_Live_Refusals is separate;
begin
   if Ada.Directories.Exists (Path) then Ada.Directories.Delete_File (Path); end if;
   Context.Global_Policy := Initial_Maximum;
   Context.Project_Policy := Initial_Maximum;
   Work :=
     (Work_Id => To_Unbounded_String ("work:authority"), Global_Remediation => To_Unbounded_String ("rem:authority"),
      Project => (To_Unbounded_String ("database:authority"), 7, To_Unbounded_String ("/authority-project")),
      Origin => Maintenance, Finding_Identities => To_Unbounded_String ("finding:authority"),
      Improve_Plan_Id => To_Unbounded_String ("PLAN-001"), Improve_Revision => 1,
      Improve_Task_Id => To_Unbounded_String ("IMP-001"),
      Improve_Content_SHA256 => To_Unbounded_String ("plan-content-sha256-v2:" & To_String (Digest ("plan"))),
      Planned_Source_Fingerprint => To_Unbounded_String ("aq-original-source"),
      Owner_Source_Binding => Null_Unbounded_String,
      Source_Binding_Reference => Null_Unbounded_String,
      Effective_Policy_Digest => R.Effective_Policy (Context.Global_Policy, Context.Project_Policy).Digest,
      State => Executing, others => <>);
   Mapping :=
     (Dispatch_Id => To_Unbounded_String ("dispatch:authority"), Work_Id => Work.Work_Id,
      Logical_Remediation => Work.Global_Remediation,
      Improve_Task => (Work.Improve_Plan_Id, 1, Work.Improve_Task_Id),
      Native_Task_Id => To_Unbounded_String ("TASK-001"),
      Authorization_Id => To_Unbounded_String ("publication-approval"), State => Published, Active => True);
   S.Open (Store, Path, True, Result);
   Check ("create authority database");
   S.Records.Save (Store, Work, Result);
   Check ("save authority work");
   S.Records.Save (Store, Mapping, Result);
   Check ("save active native mapping");
   S.Read (Store, To_String (Work.Work_Id), Row, Result);
   Check ("read immutable work payload");
   Candidate :=
     (Work_Id => Work.Work_Id, Work_Digest => To_Unbounded_String
        (Quality_Manager.Candidates.Work_Digest (To_String (Row.Payload))),
      Native =>
        (Project_Id => To_Unbounded_String ("native-authority"), Task_Id => Mapping.Native_Task_Id,
         Task_Revision => To_Unbounded_String ("revision-1"), Operation_Id => To_Unbounded_String ("native-execution"),
         Source_Fingerprint => To_Unbounded_String ("native-original-source"),
         Execution_Policy => To_Unbounded_String ("native-policy"), Generation => 1,
         Workspace_Id => To_Unbounded_String ("WS-001"), Invocation_Id => To_Unbounded_String ("INV-001")),
      Candidate_Id => Digest ("candidate"), Manifest_Digest => Digest ("manifest"),
      Request_Digest => Digest ("request"),
      Candidate_Source => To_Unbounded_String ("aq-candidate-source"), Assessment_Run => 2,
      Preliminary_Report => To_Unbounded_String
        ("preliminary-candidate-sha256-v1:" & To_String (Digest ("preliminary"))),
      Target_Satisfied => True, others => <>);
   Packet.Lease_Resource := To_Unbounded_String ("project-execution:" & Quality_Manager.Identities.Canonical_Digest
     ([Quality_Manager.Identities.Text_Value (To_String (Work.Project.Quality_Database_Id)),
       Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Work.Project.Quality_Project_Id)),
       Quality_Manager.Identities.Text_Value (To_String (Work.Project.Canonical_Path))]));
   S.Acquire_Exclusive_Lease
     (Store, To_String (Packet.Lease_Resource), "authority-owner", Now, Now + 3_600, Fence, Result);
   Check ("retain exact authority project fence");
   Advance (Executing, Awaiting_Candidate);
   Advance (Awaiting_Candidate, Candidate_Assessing);
   Advance (Candidate_Assessing, Candidate_Verifying);
   Context.Work_Id := Work.Work_Id;
   Context.Baseline :=
     (Source_Identity => Work.Planned_Source_Fingerprint, Manifest_Digest => Digest ("baseline-manifest"),
      Version => 2, others => <>);
   Context.Baseline.Files.Append
     (R.File_Entry'(Path => To_Unbounded_String ("src/calc.adb"), SHA256 => Digest ("original"), Size => 100,
                    Executable => False, Kind => R.Regular_File, Executable_Bits => 0));
   Context.Proposed := Context.Baseline;
   Context.Proposed.Source_Identity := Candidate.Candidate_Source;
   Context.Proposed.Manifest_Digest := Candidate.Manifest_Digest;
   Context.Proposed.Files.Replace_Element
     (1, (To_Unbounded_String ("src/calc.adb"), Digest ("changed"), 100, False, R.Regular_File, 0));
   R.Assess (Work, Candidate, Context.Baseline, Context.Proposed,
             Context.Global_Policy, Context.Project_Policy, Protection, Result);
   Check ("independent protection request");
   Save_Approval ("authority-resource-grant", R.Action_Name (Review_Unknown_Change),
                  To_String (Protection.Request_Digest));
   Context.Grants (Review_Unknown_Change) := Approval.Approval_Id;
   R.Decide (Store, To_String (Work.Work_Id), Context.Baseline, Context.Proposed,
             Context.Global_Policy, Context.Project_Policy, Context.Grants, Now, Protection, Result);
   Check ("live independently computed protected decision");
   Packet.Candidate := Candidate;
   Packet.Policy_Digest := To_Unbounded_String (Q.Policy_Binding (To_String (Work.Effective_Policy_Digest)));
   Packet.Lease_Owner := To_Unbounded_String ("authority-owner");
   Packet.Lease_Generation := Fence;
   Packet.Checked_At := Protection.Checked_At;
   Packet.Valid_Until := Now + 600;
   for Gate in Q.Gate_Kind loop
      Packet.Gates (Gate) :=
        (Producer => Q.Expected_Producer (Gate), State => Q.Satisfied,
         Subject_Digest => To_Unbounded_String (Quality_Manager.Candidates.Qualification_Binding (Candidate)),
         Policy_Digest => Packet.Policy_Digest, Evidence_Id => To_Unbounded_String ("simulated-owner:" & Gate'Image),
         Evidence_Digest => Digest (Gate'Image), Observed_At => Packet.Checked_At, Valid_Until => Now + 600,
         others => <>);
   end loop;
   Packet.Gates (Q.Protection).Evidence_Id := Protection.Request_Digest;
   Packet.Gates (Q.Protection).Evidence_Digest := Protection.Evidence_Digest;
   S.Record_Qualification (Store, Q.Encode (Packet), Now, Id, Result);
   Check ("retain complete independent qualification");
   Candidate.Qualification_Digest := Id;
   Advance (Candidate_Verifying, Candidate_Qualified);
   Advance (Candidate_Qualified, Awaiting_Integration);
   Context.Native :=
     [C.Baseline => Candidate.Native.Source_Fingerprint, C.Candidate => Candidate.Candidate_Id,
      C.Coordinator_Policy => Packet.Policy_Digest, C.Execution_Operation => Candidate.Native.Operation_Id,
      C.Execution_Policy => Candidate.Native.Execution_Policy, C.Fence => To_Unbounded_String ("1"),
      C.Generation => To_Unbounded_String ("1"), C.Integration_Operation => To_Unbounded_String ("native-integration"),
      C.Invocation => Candidate.Native.Invocation_Id, C.Issuer => To_Unbounded_String ("configured-authority"),
      C.Lease_Owner => Packet.Lease_Owner, C.Lease_Resource => Packet.Lease_Resource,
      C.Original_Source_SHA256 => Context.Baseline.Manifest_Digest,
      C.Project => Candidate.Native.Project_Id, C.Project_Directory => Work.Project.Canonical_Path,
      C.Qualification => Id, C.Qualification_SHA256 => To_Unbounded_String (GNAT.SHA256.Digest (Q.Encode (Packet))),
      C.Task_Id => Candidate.Native.Task_Id, C.Task_Revision => Candidate.Native.Task_Revision,
      C.Verifier_SHA256 => Digest ("configured-verifier"), C.Workspace => Candidate.Native.Workspace_Id,
      C.Workspace_Directory => To_Unbounded_String ("/authority-project/.model_runner/workspaces/one")];
   Save_Approval ("authority-integration-grant", "qualified-integration-v1", C.Request_Digest (Context.Native));
   Context.Integration_Approval := Approval.Approval_Id;
   Payload := To_Unbounded_String (Contexts.Encode (Context));
   Contexts.Decode (To_String (Payload), Loaded, Result);
   Check ("complete retained context codec");
   Assert (Contexts.Encode (Loaded) = To_String (Payload), "complete inventories, policies and grants round trip");
   Authorize (Expected => Not_Found);
   Changed := Context;
   Changed.Native (C.Original_Source_SHA256) := Digest ("substituted-original-source");
   Prepare (Changed, Stale_Evidence);
   Changed := Context;
   Changed.Baseline.Version := 1;
   Prepare (Changed, Stale_Evidence);
   Changed := Context;
   Changed.Proposed.Version := 1;
   Prepare (Changed, Stale_Evidence);
   Changed := Context;
   Changed.Native (C.Original_Source_SHA256) := Null_Unbounded_String;
   Prepare (Changed, Incompatible_Contract);
   Authorize (Expected => Not_Found);
   Changed := Context;
   Changed.Integration_Approval := Null_Unbounded_String;
   Prepare (Changed, Authorization_Required);
   Changed := Context;
   Changed.Grants (Review_Unknown_Change) := Null_Unbounded_String;
   Prepare (Changed, Authorization_Required);
   Changed := Context;
   Changed.Native (C.Fence) := To_Unbounded_String ("2");
   Prepare (Changed, Stale_Evidence);
   Changed := Context;
   Changed.Native (C.Project) := To_Unbounded_String ("substituted-project");
   Prepare (Changed, Stale_Evidence);
   Changed := Context;
   Changed.Grants (Modify_Test_Integrity) := To_Unbounded_String ("authority-resource-grant");
   Prepare (Changed, Invalid_Request);
   Changed := Context;
   Changed.Integration_Approval := To_Unbounded_String ("authority-resource-grant");
   Prepare (Changed, Authorization_Required);
   Changed := Context;
   Changed.Proposed.Files.Replace_Element
     (1, (To_Unbounded_String ("src/calc.adb"), Digest ("substituted-bytes"), 100, False, R.Regular_File, 0));
   Prepare (Changed, Authorization_Required);
   Prepare (Context);
   Prepare (Context);
   Authorize;
   Original := Reply;
   Authorize (Now + 1);
   Assert (Reply = Original, "authorization replay retains original bytes and deadline");
   Save_Approval ("authority-alternate-integration-grant", "qualified-integration-v1",
                  C.Request_Digest (Context.Native));
   Changed := Context;
   Changed.Integration_Approval := Approval.Approval_Id;
   Prepare (Changed, Integrity_Error);
   Changed := Context;
   Changed.Native (C.Integration_Operation) := To_Unbounded_String ("competing-integration");
   Save_Approval ("authority-competing-integration-grant", "qualified-integration-v1",
                  C.Request_Digest (Changed.Native));
   Changed.Integration_Approval := Approval.Approval_Id;
   Prepare (Changed, Authorization_Required);
   declare
      Document : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse (To_String (Original), Document, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "durable authority retains parseable native decision");
      Authorize (Interfaces.Unsigned_64'Value
        (Document.As_String (Document.Member (Document.Root, "expires_at"))), Stale_Evidence);
   end;
   for Field in C.Binding_Field loop
      Changed := Context;
      if Field in C.Candidate | C.Coordinator_Policy | C.Original_Source_SHA256
        | C.Qualification_SHA256 | C.Verifier_SHA256
      then
         Changed.Native (Field) := Digest ("substituted");
      elsif Field in C.Fence | C.Generation then Changed.Native (Field) := To_Unbounded_String ("2");
      elsif Field in C.Project_Directory | C.Workspace_Directory then
         Changed.Native (Field) := To_Unbounded_String ("/substituted-project");
      else Changed.Native (Field) := To_Unbounded_String ("substituted");
      end if;
      S.Authorize_Qualified_Integration (Store, C.Encode_Request (Changed.Native), Now, Reply, Result);
      Assert (Result.Kind /= Success and then Length (Reply) = 0,
              "native substitution is refused: " & Field'Image);
   end loop;
   S.Close (Store, Result);
   Check ("close authority store before service invocation");
   declare
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Request_Path);
      Ada.Text_IO.Put (File, C.Encode_Request (Context.Native));
      Ada.Text_IO.Close (File);
   end;
   Quality_Manager.Integration_Authority.Run (Path, Request_Path, Reply, Result);
   Check ("explicit independent-store authority service");
   Assert (Reply = Original, "reopened authority service returns exact original decision");
   S.Open (Store, Path, True, Result);
   Check ("reopen authority for live revocation");
   declare
      Request : Quality_Manager.Integrations.Processes.Request;
      Response : Quality_Manager.Integrations.Processes.Execution_Result;
      Installation : constant String := S.Identity (Store);
      Callback_Failure : exception;
      Raised : Boolean := False;

      procedure Invoke_CLI is
      begin
         Quality_Manager.Integrations.Processes.Execute (Request, Response);
      end Invoke_CLI;

      procedure Interrupt_Callback is
      begin
         raise Callback_Failure;
      end Interrupt_Callback;
   begin
      Request.Executable := To_Unbounded_String (Ada.Directories.Full_Name ("../bin/quality-manager"));
      Request.Working_Directory := To_Unbounded_String ("/tmp");
      Request.Timeout_Seconds := 15;
      for Arg of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["authorize-integration", "--database", Path, "--request", Request_Path, "--format", "json"])
      loop
         Request.Arguments.Append (To_Unbounded_String (Arg));
      end loop;
      S.With_Independent_Writer (Store, Invoke_CLI'Access, Result);
      Check ("yield process lock across real independent authority CLI");
      Assert (Response.Started and then not Response.Timed_Out and then Response.Exit_Status = 0,
              "authority CLI runs with empty environment: " & To_String (Response.Error_Output));
      Assert (To_String (Response.Standard_Output) = To_String (Original) & ASCII.LF,
              "separate authority process returns only its original exact JSON decision");
      Assert (S.Is_Open (Store) and then S.Identity (Store) = Installation,
              "coordinator reopens the same installation after external authority commits");
      begin
         S.With_Independent_Writer (Store, Interrupt_Callback'Access, Result);
      exception
         when Callback_Failure => Raised := True;
      end;
      Assert (Raised and then S.Is_Open (Store) and then S.Identity (Store) = Installation,
              "callback exception propagates after restoring the original handle");
   end;
   Test_Qualified_Dispatch;
   Test_Live_Refusals;
   S.Put
     (Store, (Kind => S.Event_Record, Entity_Key => To_Unbounded_String ("approval-rejection:authority-resource-grant"),
               State => To_Unbounded_String ("REJECTED"),
               Payload => To_Unbounded_String ("operator revoked resource grant"),
               Terminal => True, Generation => 1, others => <>), Result);
   Check ("retain live resource revocation");
   Authorize (Expected => Authorization_Required);
   S.Close (Store, Result);
   Check ("close authority fixture");
end Test_Integration_Authority;
