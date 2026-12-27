with Ada.Calendar;
with Ada.Calendar.Conversions;
with Quality_Manager.Candidates;

separate (Quality_Manager_Test_Suite)
procedure Test_Candidate_Progress (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package C renames Quality_Manager.Candidates;
   use Quality_Manager.Model;
   use Quality_Manager.Results;
   Path : constant String := "/tmp/quality-manager-candidate-progress.database";
   Store : Quality_Manager.Storage.Store;
   Result : Operation_Result;
   Row : Quality_Manager.Storage.Stored_Entity;
   Value, Loaded, Changed : C.Evidence;
   Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
   Project : constant Quality_Manager.Identities.Project_Key :=
     (To_Unbounded_String ("database:candidate"), 7, To_Unbounded_String ("/candidate-project"));
   Work : constant Quality_Manager.Storage.Schema.Work_Item :=
     (Work_Id => To_Unbounded_String ("work:candidate"), Global_Remediation => To_Unbounded_String ("rem:candidate"),
      Project => Project, Origin => Maintenance, Finding_Identities => To_Unbounded_String ("finding:candidate"),
      Priority => 1, Baseline_Assessment_Run => 1, Improve_Plan_Id => To_Unbounded_String ("PLAN-001"),
      Improve_Revision => 1, Improve_Task_Id => To_Unbounded_String ("IMP-001"),
      Improve_Content_SHA256 => To_Unbounded_String ("plan-content"),
      Planned_Source_Fingerprint => To_Unbounded_String ("planned-source"),
      Owner_Source_Binding => Null_Unbounded_String,
      Source_Binding_Reference => Null_Unbounded_String,
      Effective_Policy_Digest => To_Unbounded_String ("policy"), Protection_Policy_Digest => Null_Unbounded_String,
      State => Executing, Outcome => No_Outcome);
   Mapping : constant Quality_Manager.Storage.Schema.Dispatch :=
     (Dispatch_Id => To_Unbounded_String ("dispatch:candidate"), Work_Id => Work.Work_Id,
      Logical_Remediation => Work.Global_Remediation,
      Improve_Task => (Work.Improve_Plan_Id, 1, Work.Improve_Task_Id),
      Native_Task_Id => To_Unbounded_String ("TASK-001"), Authorization_Id => To_Unbounded_String ("approval"),
      State => Published, Active => True);
   Fence : Interfaces.Unsigned_64 := 0;
   Generation : Interfaces.Unsigned_64 := 1;

   function Digest (Text : String) return Unbounded_String is
     (To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
       ([Quality_Manager.Identities.Text_Value (Text)])));

   function Resource (Prefix : String) return String is
     (Prefix & Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Project.Quality_Database_Id)),
          Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Project.Quality_Project_Id)),
          Quality_Manager.Identities.Text_Value (To_String (Project.Canonical_Path))]));

   procedure Advance (From, Target : Work_State; Expected : Result_Kind := Success) is
   begin
      Quality_Manager.Storage.Advance_Candidate
        (Store, Value, From, Target, Generation, "candidate-owner", Fence, Now, "candidate progress", Result);
      Assert (Result.Kind = Expected, From'Image & " -> " & Target'Image & ": " & Message (Result));
      if Result.Kind = Success then Generation := Generation + 1; end if;
   end Advance;

   procedure Save_Receipt (Key, Binding : String) is
   begin
      Quality_Manager.Storage.Put
        (Store, (Kind => Quality_Manager.Storage.Verification_Record, Entity_Key => To_Unbounded_String (Key),
                 State => To_Unbounded_String ("candidate-qualified-v1"), Payload => To_Unbounded_String (Binding),
                 Terminal => True, Generation => 1, others => <>), Result);
      Assert (Result.Kind = Authorization_Required, "generic writes cannot forge independent qualification receipts");
   end Save_Receipt;
   procedure Test_Qualification_Storage is separate;
   procedure Check_Unqualified_Retry is separate;
   procedure Check_Correction (Budget : Positive; Regression, Compilation : Boolean := False) is separate;
begin
   if Ada.Directories.Exists (Path) then Ada.Directories.Delete_File (Path); end if;
   Quality_Manager.Storage.Open (Store, Path, True, Result);
   Assert (Result.Kind = Success, "candidate store created");
   Quality_Manager.Storage.Records.Save (Store, Work, Result);
   Assert (Result.Kind = Success, "candidate work saved");
   Quality_Manager.Storage.Records.Save (Store, Mapping, Result);
   Assert (Result.Kind = Success, "candidate active dispatch saved");
   Quality_Manager.Storage.Read (Store, To_String (Work.Work_Id), Row, Result);
   Value.Work_Id := Work.Work_Id;
   Value.Work_Digest := To_Unbounded_String (C.Work_Digest (To_String (Row.Payload)));
   Value.Native :=
     (Project_Id => To_Unbounded_String ("native-project"), Task_Id => Mapping.Native_Task_Id,
      Task_Revision => To_Unbounded_String ("revision-1"), Operation_Id => To_Unbounded_String ("native-operation"),
      Source_Fingerprint => To_Unbounded_String ("native-source"),
      Execution_Policy => To_Unbounded_String ("native-policy"),
      Generation => 2, Workspace_Id => To_Unbounded_String ("WS-002"),
      Invocation_Id => To_Unbounded_String ("INV-002"));
   Result := C.Validate (Value, Awaiting_Candidate);
   Assert (Result.Kind = Success, "ended native provenance is complete");
   C.Decode (C.Encode (Value), Loaded, Result);
   Assert (Result.Kind = Success and then C.Encode (Value) = C.Encode (Loaded), "candidate JSON exact round trip");
   C.Decode ("{}", Loaded, Result);
   Assert (Result.Kind = Integrity_Error, "incomplete candidate JSON refused");
   Changed := Value;
   Changed.Version := 2;
   C.Decode (C.Encode (Changed), Loaded, Result);
   Assert (Result.Kind = Incompatible_Contract, "unknown candidate contract refused");
   Changed := Value;
   Changed.Candidate_Id := To_Unbounded_String ("not-a-digest");
   C.Decode (C.Encode (Changed), Loaded, Result);
   Assert (Result.Kind = Integrity_Error, "malformed optional binding refused before later stages");
   Changed := Value;
   Changed.Native.Generation := 0;
   Result := C.Validate (Changed, Awaiting_Candidate);
   Assert (Result.Kind = Not_Ready, "zero native generation is missing evidence");
   Quality_Manager.Storage.Transition_Work
     (Store, To_String (Work.Work_Id), Executing, Awaiting_Candidate, "bypass", "bypass", "INV-002", Result);
   Assert (Result.Kind = Not_Ready, "generic transition cannot bypass exact evidence");
   Quality_Manager.Storage.Transition_Work
     (Store, To_String (Work.Work_Id), Executing, Awaiting_Assessment, "bypass", "bypass", "run:7", Result);
   Assert (Result.Kind = Not_Ready, "remediation cannot use the read-only assessment shortcut");
   Quality_Manager.Storage.Put
     (Store, (Kind => Quality_Manager.Storage.Candidate_Record, Entity_Key => To_Unbounded_String ("forged"),
              Generation => 1, others => <>), Result);
   Assert (Result.Kind = Authorization_Required, "generic insertion cannot forge candidate evidence");
   Quality_Manager.Storage.Acquire_Exclusive_Lease
     (Store, Resource ("project-execution:"), "candidate-owner", Now, Now + 3_600, Fence, Result);
   Assert (Result.Kind = Success, "project candidate fence acquired");
   Quality_Manager.Storage.Advance_Candidate
     (Store, Value, Executing, Awaiting_Candidate, Generation, "other-owner", Fence, Now, "candidate progress", Result);
   Assert (Result.Kind = Authorization_Required, "wrong candidate owner refused");
   Quality_Manager.Storage.Advance_Candidate
     (Store, Value, Executing, Awaiting_Candidate, Generation, "candidate-owner", Fence + 1, Now,
      "candidate progress", Result);
   Assert (Result.Kind = Authorization_Required, "stale candidate fence refused");
   Quality_Manager.Storage.Release_Lease
     (Store, Resource ("project-execution:"), "candidate-owner", Fence, Result);
   Assert (Result.Kind = Success, "candidate lease released before backdated request");
   Quality_Manager.Storage.Advance_Candidate
     (Store, Value, Executing, Awaiting_Candidate, Generation, "candidate-owner", Fence, 1,
      "candidate progress", Result);
   Assert (Result.Kind = Authorization_Required, "backdated caller clock cannot revive an expired fence");
   Quality_Manager.Storage.Acquire_Exclusive_Lease
     (Store, Resource ("project-execution:"), "candidate-owner", Now, Now + 3_600, Fence, Result);
   Assert (Result.Kind = Success, "candidate lease reacquired with a new fence");
   Changed := Value;
   Changed.Work_Digest := Digest ("wrong-work-payload");
   Quality_Manager.Storage.Advance_Candidate
     (Store, Changed, Executing, Awaiting_Candidate, Generation, "candidate-owner", Fence, Now,
      "candidate progress", Result);
   Assert (Result.Kind = Integrity_Error, "candidate cannot substitute the stored work payload");
   declare
      Missing : Quality_Manager.Storage.Schema.Work_Item := Work;
      Missing_Evidence : C.Evidence := Value;
   begin
      Missing.Work_Id := To_Unbounded_String ("work:missing-registered-source");
      Missing.Planned_Source_Fingerprint := Null_Unbounded_String;
      Quality_Manager.Storage.Records.Save (Store, Missing, Result);
      Assert (Result.Kind = Success, "missing-source rejection fixture is persisted");
      Quality_Manager.Storage.Read (Store, To_String (Missing.Work_Id), Row, Result);
      Assert (Result.Kind = Success, "missing-source rejection fixture is readable");
      Missing_Evidence.Work_Id := Missing.Work_Id;
      Missing_Evidence.Work_Digest := To_Unbounded_String (C.Work_Digest (To_String (Row.Payload)));
      Quality_Manager.Storage.Advance_Candidate
        (Store, Missing_Evidence, Executing, Awaiting_Candidate, 1, "candidate-owner", Fence, Now,
         "candidate progress", Result);
      Assert (Result.Kind = Not_Ready and then Ada.Strings.Fixed.Index
                (Message (Result), "registered source identity is missing") > 0,
              "native evidence cannot replace a missing registered-source identity");
   end;
   Changed := Value;
   Changed.Native.Task_Id := To_Unbounded_String ("TASK-OTHER");
   Quality_Manager.Storage.Advance_Candidate
     (Store, Changed, Executing, Awaiting_Candidate, Generation, "candidate-owner", Fence, Now,
      "candidate progress", Result);
   Assert (Result.Kind = Integrity_Error, "candidate cannot substitute its published native task");
   Advance (Executing, Awaiting_Candidate);
   Assert (Value.Native.Source_Fingerprint /= Work.Planned_Source_Fingerprint,
           "native and AQ fingerprint domains remain independently bound");
   Quality_Manager.Storage.Advance_Candidate
     (Store, Value, Executing, Awaiting_Candidate, 1, "candidate-owner", Fence, Now, "candidate progress", Result);
   Assert (Result.Kind = Success, "exact committed candidate progress replays without another mutation");
   Changed := Value;
   Changed.Native.Invocation_Id := To_Unbounded_String ("different-invocation");
   Quality_Manager.Storage.Advance_Candidate
     (Store, Changed, Executing, Awaiting_Candidate, 1, "candidate-owner", Fence, Now, "candidate progress", Result);
   Assert (Result.Kind = Integrity_Error, "same event cannot adopt substituted native execution");
   Changed := Value;
   Changed.Native.Source_Fingerprint := To_Unbounded_String ("different-native-source");
   Quality_Manager.Storage.Advance_Candidate
     (Store, Changed, Executing, Awaiting_Candidate, 1, "candidate-owner", Fence, Now, "candidate progress", Result);
   Assert (Result.Kind = Integrity_Error, "recorded native source identity cannot be substituted");
   declare
      Saved : aliased Quality_Manager.Storage.Candidate_Fence;
   begin
      Quality_Manager.Storage.Read_Candidate (Store, To_String (Work.Work_Id), Loaded, Result, Saved'Access);
      Assert (Result.Kind = Success and then Saved.Owner = "candidate-owner" and then Saved.Generation = Fence,
              "candidate event retains its exact project fence");
   end;
   Assert (Result.Kind = Success and then C.Encode (Loaded) = C.Encode (Value), "atomic native evidence retained");
   Advance (Awaiting_Candidate, Candidate_Assessing, Not_Ready);
   Value.Candidate_Id := Digest ("candidate");
   Value.Manifest_Digest := Digest ("manifest");
   Value.Request_Digest := Digest ("request");
   Value.Candidate_Source := To_Unbounded_String ("candidate-source");
   Advance (Awaiting_Candidate, Candidate_Qualified, Invalid_Request);
   declare
      protected Outcomes is
         procedure Record_Result (Status : Operation_Result);
         function Valid return Boolean;
         function Detail return String;
      private
         Accepted, Refused : Natural := 0;
         Diagnostic : Unbounded_String;
      end Outcomes;
      protected body Outcomes is
         procedure Record_Result (Status : Operation_Result) is
         begin
            if Status.Kind = Success then Accepted := Accepted + 1;
            elsif Status.Kind = Integrity_Error then Refused := Refused + 1; end if;
            Append (Diagnostic, Status.Kind'Image & ":" & Message (Status) & "; ");
         end Record_Result;
         function Valid return Boolean is (Accepted = 1 and then Refused = 1);
         function Detail return String is (To_String (Diagnostic));
      end Outcomes;
      task type Writer (Alternative : Boolean);
      task body Writer is
         Proposed : C.Evidence := Value;
         Status : Operation_Result;
      begin
         if Alternative then Proposed.Manifest_Digest := Digest ("alternative-manifest"); end if;
         Quality_Manager.Storage.Advance_Candidate
           (Store, Proposed, Awaiting_Candidate, Candidate_Assessing, Generation,
            "candidate-owner", Fence, Now, "candidate progress", Status);
         Outcomes.Record_Result (Status);
      end Writer;
   begin
      declare
         First : Writer (False);
         Second : Writer (True);
      begin
         null;
      end;
      Assert (Outcomes.Valid, "concurrent candidate writers retain one event: " & Outcomes.Detail);
   end;
   Generation := Generation + 1;
   Quality_Manager.Storage.Read_Candidate (Store, To_String (Work.Work_Id), Value, Result);
   Assert (Result.Kind = Success, "read exact winner of concurrent candidate progress");
   Advance (Candidate_Assessing, Candidate_Verifying, Not_Ready);
   Value.Assessment_Run := 7;
   Advance (Candidate_Assessing, Candidate_Verifying);
   Advance (Candidate_Verifying, Candidate_Qualified, Not_Ready);
   Value.Preliminary_Report := To_Unbounded_String
     ("preliminary-candidate-sha256-v1:" & To_String (Digest ("preliminary")));
   Value.Target_Satisfied := True;
   Value.Qualification_Digest := Digest ("independent-qualification");
   Advance (Candidate_Verifying, Candidate_Qualified, Not_Found);
   Changed := Value;
   Value.Qualification_Digest := Digest ("wrong-qualification");
   Save_Receipt ("candidate-qualification:" & To_String (Value.Qualification_Digest), "another-subject");
   Advance (Candidate_Verifying, Candidate_Qualified, Not_Found);
   Value := Changed;
   Record_Qualification_Fixture (Store, Value, "candidate-owner", Fence, Now, Result);
   Assert (Result.Kind = Success, "complete independent qualification is retained: " & Message (Result));
   Test_Qualification_Storage;
   Advance (Candidate_Verifying, Candidate_Qualified);
   Advance (Candidate_Qualified, Awaiting_Integration);
   Fence := 0;
   Quality_Manager.Storage.Acquire_Exclusive_Lease
     (Store, Resource ("project-integration:"), "candidate-owner", Now, Now + 3_600, Fence, Result);
   Assert (Result.Kind = Success, "integration fence acquired separately");
   Advance (Awaiting_Integration, Awaiting_Assessment, Not_Ready);
   Value.Integration_Operation := To_Unbounded_String ("integration-operation");
   Advance (Awaiting_Integration, Awaiting_Assessment, Not_Ready);
   Value.Integrated_Native_Source := To_Unbounded_String ("integrated-native-source");
   Advance (Awaiting_Integration, Awaiting_Assessment);
   Advance (Awaiting_Assessment, Verifying);
   declare
      Quality : Quality_Manager.Integrations.Quality.Adapter;
      Planner : Quality_Manager.Integrations.Improve.Adapter;
      Native : Quality_Manager.Integrations.Runner.Task_Snapshot;
      Request : Quality_Manager.Verification.Remediation_Request;
      Decision : Quality_Manager.Verification.Verification_Decision;
   begin
      Quality_Manager.Integrations.Quality.Initialize (Quality, "/bin/false", "not-used.db");
      Quality_Manager.Integrations.Improve.Initialize
        (Planner, "/bin/false", "not-used.toml", "not-used-quality.db", "not-used-improve.db");
      Request.Work_Id := Work.Work_Id;
      Request.Project := Work.Project;
      Request.Baseline_Assessment := 1;
      Request.Improve_Plan_Id := Work.Improve_Plan_Id;
      Request.Improve_Plan_Revision := Work.Improve_Revision;
      Request.Improve_Task_Id := To_Unbounded_String ("IMP-OTHER");
      Request.Candidate_Source := Value.Candidate_Source;
      Request.Candidate_Revision := To_Unbounded_String ("registered-revision");
      Request.Policy_Fingerprint := Work.Effective_Policy_Digest;
      Request.Contract_Digest := To_Unbounded_String ("final-contract");
      Request.Assessment_Operation := 1_234;
      Request.Improve_Operation := 1_235;
      Native.State := Quality_Manager.Integrations.Runner.Completed_State;
      Native.Workspace_State := To_Unbounded_String ("integrated");
      Native.Source_Fingerprint := Value.Integrated_Native_Source;
      Native.Project_Identity := Value.Native.Project_Id;
      Native.Task_Id := Value.Native.Task_Id;
      Native.Task_Revision := Value.Native.Task_Revision;
      Native.Operation_Id := Value.Native.Operation_Id;
      Native.Execution_Policy := Value.Native.Execution_Policy;
      Native.Execution_Generation := To_Unbounded_String ("2");
      Quality_Manager.Verification.Verify_Remediation
        (Store, Quality, Planner, Native, Request, Decision, Result, "candidate-owner", Fence, Now);
      Assert (Result.Kind = Stale_Evidence and then not Decision.Verified,
              "final verification cannot substitute the independently qualified Improve task");
      Request.Improve_Task_Id := Work.Improve_Task_Id;
      Native.Task_Revision := To_Unbounded_String ("different-task-revision");
      Quality_Manager.Verification.Verify_Remediation
        (Store, Quality, Planner, Native, Request, Decision, Result, "candidate-owner", Fence, Now);
      Assert (Result.Kind = Stale_Evidence and then not Decision.Verified,
              "final verification refuses native definition drift before external assessment");
      Native.Task_Revision := Value.Native.Task_Revision;
      Native.Source_Fingerprint := To_Unbounded_String ("changed-native-source-after-integration");
      Quality_Manager.Verification.Verify_Remediation
        (Store, Quality, Planner, Native, Request, Decision, Result, "candidate-owner", Fence, Now);
      Assert (Result.Kind = Stale_Evidence and then not Decision.Verified,
              "final verification refuses changes to the exact integrated native source");
      Quality_Manager.Storage.Read (Store, "journal:1234", Row, Result);
      Assert (Result.Kind = Not_Found, "rejected verification identities create no external assessment intent");
   end;
   Advance (Verifying, Integration_Recovery, Not_Ready);
   Value.Final_Verification := To_Unbounded_String ("verification:negative-exact-source");
   Advance (Verifying, Integration_Recovery);
   Quality_Manager.Storage.Close (Store, Result);
   Quality_Manager.Storage.Open (Store, Path, False, Result);
   Assert (Result.Kind = Success, "candidate recovery store reopens read-only");
   Quality_Manager.Storage.Read_Candidate (Store, To_String (Work.Work_Id), Loaded, Result);
   Assert (Result.Kind = Success and then C.Encode (Loaded) = C.Encode (Value), "recovery retains complete evidence");
   Assert (C.Preserves (Value, Loaded), "recovery preserves established immutable evidence");
   Changed := Value;
   Changed.Request_Digest := Digest ("substituted-request");
   Assert (not C.Preserves (Value, Changed), "recovery rejects original request substitution");
   Quality_Manager.Storage.Close (Store, Result);
   Check_Unqualified_Retry;
   Check_Correction (1, Compilation => True);
   Check_Correction (2, Compilation => True);
   Check_Correction (1);
   Check_Correction (2);
   Check_Correction (2, Regression => True);
end Test_Candidate_Progress;
