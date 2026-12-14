with GNAT.SHA256;
with Quality_Manager.Candidates;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Integration_Contexts;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Integrations.JSON_CLI;

separate (Quality_Manager.Releases)
procedure Resolve_Provenance
  (Item : in out Context; Candidate : Storage.Schema.Release;
   References : out Evidence_References; Chain : out Unbounded_String;
   Create_Missing : Boolean; Result : out Operation_Result) is
   use type Storage.Operation_Binding_Kind;
   Invalid_Provenance : exception;
   Maximum_References : constant Positive := 2_048;
   Total : Natural := 0;
   Expected_Source, Expected_Commit : Unbounded_String;

   procedure Require (Condition : Boolean; Stage : String := "record validation") is
   begin
      if not Condition then raise Invalid_Provenance with Stage; end if;
   end Require;

   procedure Read (Key : String; Kind : Storage.Record_Kind; Value : out Storage.Stored_Entity) is
   begin
      Storage.Read (Item.Database.all, Key, Value, Result);
      Require (Result.Kind = Success and then Value.Kind = Kind, "resolve " & Key);
   end Read;

   procedure Append_Reference (Value : Storage.Stored_Entity) is
      Text : constant String := To_String (Value.Entity_Key) & "@sha256:" & Record_Digest (Value);
   begin
      case Value.Kind is
         when Storage.Approval_Record => Append (References.Authorization_Audit, Text & ASCII.LF);
         when Storage.Attempt_Record => Append (References.Native_Audit, Text & ASCII.LF);
         when Storage.Verification_Record => Append (References.Regression_Evidence, Text & ASCII.LF);
         when Storage.Journal_Record =>
            if Ada.Strings.Fixed.Index (To_String (Value.Payload), "kind=model-runner-") = 1
              or else Ada.Strings.Fixed.Index (To_String (Value.Payload), "kind=qualified-native-integration-v1") = 1
            then
               Append (References.Native_Audit, Text & ASCII.LF);
            elsif Ada.Strings.Fixed.Index (To_String (Value.Payload), "kind=authoritative-assessment") = 1 then
               Append (References.Regression_Evidence, Text & ASCII.LF);
            else
               Append (References.Improve_Audit, Text & ASCII.LF);
            end if;
         when Storage.Event_Record =>
            if Ada.Strings.Fixed.Index (To_String (Value.Entity_Key), "integration-authorization:") = 1 then
               Append (References.Authorization_Audit, Text & ASCII.LF);
            elsif Ada.Strings.Fixed.Index (To_String (Value.Entity_Key), "integration-") = 1 then
               Append (References.Native_Audit, Text & ASCII.LF);
            end if;
         when others => null;
      end case;
   end Append_Reference;

   procedure Resolve_Edge (Generation : Positive) is
      Base : constant String := "release-lineage:" & To_String (Candidate.Release_Id) & ":" & N (Generation);
      Header, Previous, Current, Reference, Value : Storage.Stored_Entity;
      Count : Natural := 0;
      Hashes, Records : Unbounded_String;

      procedure Pin (Key : String; Kind : Storage.Record_Kind) is
      begin
         if Count = Maximum_References then raise Release_Policy.Inventory_Limit_Error; end if;
         Read (Key, Kind, Value);
         Count := Count + 1;
         Reference :=
           (Internal_Id => 1, Kind => Storage.Release_Record,
            Entity_Key => To_Unbounded_String (Base & ":" & N (Count)), State => To_Unbounded_String ("REFERENCE"),
            Payload => To_Unbounded_String
              ("{""key"":" & Q (Key) & ",""sha256"":" & Q (Record_Digest (Value))
               & ",""kind"":" & Q (Kind'Image) & "}"), Terminal => True, Generation => 1);
         Storage.Put (Item.Database.all, Reference, Result);
         Require (Result.Kind = Success);
         Append (Hashes, Record_Digest (Reference));
      end Pin;

      procedure Pin_Assessment_Binding (Operation : Identities.Operation_Id; Key, Work_Id : String) is
         Request : Verification.Assessment_Request;
         Blob : Unbounded_String;
      begin
         Verification.Read_Assessment_Request (Item.Database.all, Operation, Request, Result);
         Require (Result.Kind = Success and then To_String (Request.Work_Id) = Work_Id
           and then Identities.Equal (Request.Project, Candidate.Project)
           and then To_String (Request.Candidate_Source) = JSON_String (To_String (Current.Payload), "source")
           and then To_String (Request.Policy_Fingerprint) = JSON_String (To_String (Current.Payload), "policy")
           and then To_String (Request.Toolchain_Fingerprint) =
             JSON_String (To_String (Current.Payload), "toolchain"), "durable assessment bindings");
         for Binding in Storage.Operation_Binding_Kind loop
            Storage.Read_Operation_Binding (Item.Database.all, Operation, Binding, Blob, Result);
            Require (Result.Kind = Success, "durable assessment chunks");
            for Index in 1 .. (Length (Blob) + 255) / 256 loop
               Pin (Key & ":" & (if Binding = Storage.Producer_Request then "request_binding" else "request_context")
                    & ":" & N (Index), Storage.Metadata_Record);
            end loop;
         end loop;
      end Pin_Assessment_Binding;

      procedure Pin_Journal
        (Operation : Identities.Operation_Id; Kind : String; External : String := ""; Work_Id : String := "") is
         Key : constant String := "journal:" & Ada.Strings.Fixed.Trim (Operation'Image, Ada.Strings.Both);
         Expected : constant String :=
           (if External /= "" then External
            elsif Kind = "improve-task-verification" then
              "improve-verification:" & Ada.Strings.Fixed.Trim (Operation'Image, Ada.Strings.Both)
            else Dispatch.Operation_Name (Operation));
         Durable : Boolean := False;
      begin
         Read (Key, Storage.Journal_Record, Value);
         Durable := Kind = "authoritative-assessment" and then
           Ada.Strings.Fixed.Index (To_String (Value.Payload), "kind=authoritative-assessment-v2" & ASCII.LF) = 1;
         Require (Value.Terminal and then To_String (Value.State) = Journal.Journal_State'Image (Journal.Committed)
           and then (Durable or else
             Ada.Strings.Fixed.Index (To_String (Value.Payload), "kind=" & Kind & ASCII.LF) = 1)
           and then Ada.Strings.Fixed.Index
             (To_String (Value.Payload) & ASCII.LF, ASCII.LF & "external_id=" & Expected & ASCII.LF) > 0,
           "committed " & Kind & ": " & Key);
         Pin (Key, Storage.Journal_Record);
         if Durable then
            Pin_Assessment_Binding (Operation, Key, Work_Id);
         end if;
      end Pin_Journal;

      procedure Pin_Blob
        (Key : String; Kind : Storage.Record_Kind; Maximum : Positive; Expected_Length : Natural := 0) is
         Header : Storage.Stored_Entity;
      begin
         Read (Key, Kind, Header);
         declare
            Pointer : constant String := To_String (Header.Payload);
            Colon : Natural := 0;
         begin
            for Index in Pointer'Range loop
               if Pointer (Index) = ':' then Colon := Index; end if;
            end loop;
            Require (Colon > Pointer'First and then Colon < Pointer'Last, "immutable blob reference");
            declare
               Size : constant String := Pointer (Colon + 1 .. Pointer'Last);
               Length : constant Natural := Natural'Value (Size);
            begin
               Require (Length in 1 .. Maximum and then N (Length) = Size
                 and then (Expected_Length = 0 or else Length = Expected_Length), "complete immutable blob size");
               Pin (Key, Kind);
               for Index in 1 .. (Length + 255) / 256 loop
                  Pin (Key & ":payload:" & N (Index), Storage.Metadata_Record);
               end loop;
            end;
         end;
      end Pin_Blob;

      procedure Pin_Qualified_Integration
        (Work : Storage.Schema.Work_Item; Execution : Identities.Operation_Id; Verification_Key : String) is
         package C renames Quality_Manager.Integration_Contracts;
         Subject : Quality_Manager.Candidates.Evidence;
         Context : Quality_Manager.Integration_Contexts.Context;
         Context_Text, Outcome_Text, Qualification_Text : Unbounded_String;
         Native : Quality_Manager.Integrations.Runner.Qualified_Outcome;
         Response : Quality_Manager.Integrations.JSON_CLI.Response;
      begin
         Storage.Read_Candidate (Item.Database.all, To_String (Work.Work_Id), Subject, Result);
         Require (Result.Kind = Success and then To_String (Subject.Final_Verification) = Verification_Key,
                  "exact final candidate verification");
         Storage.Read_Integration_Context
           (Item.Database.all, To_String (Subject.Integration_Operation), Context_Text, Result);
         Require (Result.Kind = Success, "complete qualified integration context");
         Quality_Manager.Integration_Contexts.Decode
           (To_String (Context_Text), Context, Result, Historical => True);
         Require (Result.Kind = Success and then Context.Work_Id = Work.Work_Id
           and then C.Matches_Candidate (Context.Native, Subject, To_String (Work.Project.Canonical_Path))
           and then To_String (Context.Native (C.Execution_Operation)) = Dispatch.Operation_Name (Execution),
           "exact qualified integration subject");
         Storage.Read_Integration_Outcome
           (Item.Database.all, To_String (Subject.Integration_Operation), Outcome_Text, Result);
         Require (Result.Kind = Success, "complete native application and original authority evidence");
         Response := (Status => Make_Result (Success), Document => Outcome_Text, others => <>);
         Quality_Manager.Integrations.Runner.Decode_Qualified_Outcome (Response, Context.Native, Native, Result);
         Require (Result.Kind = Success and then Native.Snapshot.Source_Fingerprint = Subject.Integrated_Native_Source,
                  "exact applied native source");
         Storage.Read_Qualification
           (Item.Database.all, To_String (Subject.Qualification_Digest), Qualification_Text, Result);
         Require (Result.Kind = Success and then GNAT.SHA256.Digest (To_String (Qualification_Text)) =
           To_String (Context.Native (C.Qualification_SHA256)), "complete independent qualification evidence");
         Pin ("candidate-qualification:" & To_String (Subject.Qualification_Digest), Storage.Verification_Record);
         Pin_Blob ("qualification-evidence:" & To_String (Subject.Qualification_Digest), Storage.Event_Record,
                    16_384, Length (Qualification_Text));
         Pin_Blob ("integration-context:" & To_String (Subject.Integration_Operation), Storage.Event_Record,
                    Quality_Manager.Integration_Contexts.Maximum_Bytes, Length (Context_Text));
         Pin_Blob ("integration-authorization:" & To_String (Subject.Integration_Operation),
                    Storage.Event_Record, 16_384);
         Pin_Blob ("integration-outcome:" & To_String (Subject.Integration_Operation), Storage.Event_Record,
                    65_536, Length (Outcome_Text));
         for Grant of Context.Grants loop
            if Length (Grant) > 0 then Pin ("approval:" & To_String (Grant), Storage.Approval_Record); end if;
         end loop;
         Pin ("approval:" & To_String (Context.Integration_Approval), Storage.Approval_Record);
         declare
            Operation : constant Identities.Operation_Id := Identities.Operation_Identity
              ("qualified-native-integration-v1", To_String (Subject.Integration_Operation));
            Key : constant String := "journal:" & Ada.Strings.Fixed.Trim (Operation'Image, Ada.Strings.Both);
            Blob : Unbounded_String;
         begin
            Pin_Journal (Operation, "qualified-native-integration-v1", To_String (Subject.Integration_Operation));
            for Binding in Storage.Operation_Binding_Kind loop
               Storage.Read_Operation_Binding (Item.Database.all, Operation, Binding, Blob, Result);
               Require (Result.Kind = Success, "complete qualified journal binding");
               for Index in 1 .. (Length (Blob) + 255) / 256 loop
                  Pin (Key & ":" & (if Binding = Storage.Producer_Request then "request_binding" else "request_context")
                       & ":" & N (Index), Storage.Metadata_Record);
               end loop;
            end loop;
         end;
      end Pin_Qualified_Integration;

      procedure Capture is
         Verifications : Storage.Entity_Vectors.Vector;
         Work : Storage.Schema.Work_Item;
         Mapping : Storage.Schema.Dispatch;
         Approval, Attempt_Record : Storage.Stored_Entity;
         Attempt_Number : Positive;
         Operation : Identities.Operation_Id;
         Found : Boolean := False;
      begin
         Pin (To_String (Previous.Entity_Key), Storage.Release_Record);
         Pin (To_String (Current.Entity_Key), Storage.Release_Record);
         Storage.List (Item.Database.all, Storage.Verification_Record, Verifications, 100_000, Result);
         Require (Result.Kind = Success);
         for Verification of Verifications loop
            declare
               Payload : constant String := To_String (Verification.Payload);
            begin
               if JSON_String (Payload, "source_fingerprint") = JSON_String (To_String (Current.Payload), "source") then
                  Storage.Decoding.Read_Work (Item.Database.all, JSON_String (Payload, "work_id"), Work, Result);
                  Require (Result.Kind = Success);
                  if Identities.Equal (Work.Project, Candidate.Project)
                    and then Work.Planned_Source_Fingerprint = Expected_Source
                  then
                     Require (Work.State = Model.Verified and then Length (Work.Improve_Task_Id) > 0
                       and then Length (Work.Improve_Plan_Id) > 0 and then Work.Improve_Revision > 0
                       and then Length (Work.Improve_Content_SHA256) > 0
                       and then Length (Work.Effective_Policy_Digest) > 0
                       and then Work.Baseline_Assessment_Run > 0 and then Verification.Terminal
                       and then JSON_String (Payload, "native_result") = "COMPLETED_STATE"
                       and then JSON_String (Payload, "improve_result") = "verified"
                       and then Natural'Value (JSON_String (Payload, "regression_result")) = 0
                       and then JSON_Natural (Payload, "assessment_run") > 0
                       and then JSON_String (Payload, "candidate_revision") =
                         JSON_String (Payload, "source_fingerprint")
                       and then JSON_String (Payload, "policy_fingerprint") =
                         JSON_String (To_String (Current.Payload), "policy")
                       and then JSON_String (Payload, "toolchain_fingerprint") = JSON_String
                         (To_String (Current.Payload), "toolchain"),
                       "verified work identity: state=" & Work.State'Image
                       & ", native=" & JSON_String (Payload, "native_result")
                       & ", improve=" & JSON_String (Payload, "improve_result")
                       & ", run=" & N (JSON_Natural (Payload, "assessment_run"))
                       & ", source=" & JSON_String (Payload, "candidate_revision")
                       & ", policy=" & JSON_String (Payload, "policy_fingerprint")
                       & ", toolchain=" & JSON_String (Payload, "toolchain_fingerprint"));
                     Storage.Decoding.Read_Active_Dispatch
                       (Item.Database.all, To_String (Work.Global_Remediation), Mapping, Result);
                     Require (Result.Kind = Success and then Mapping.Work_Id = Work.Work_Id
                       and then Mapping.Improve_Task.Plan_Id = Work.Improve_Plan_Id
                       and then Mapping.Improve_Task.Revision = Work.Improve_Revision
                       and then Mapping.Improve_Task.Task_Id = Work.Improve_Task_Id
                       and then Length (Mapping.Native_Task_Id) > 0
                       and then To_String (Mapping.Dispatch_Id) = Identities.Dispatch_Identity
                         (To_String (Work.Work_Id), To_String (Work.Improve_Plan_Id), Positive (Work.Improve_Revision),
                          To_String (Work.Improve_Task_Id)), "exact task mapping");
                     Require (JSON_String (Payload, "contract_digest") = Identities.Canonical_Digest
                       ([Identities.Text_Value (To_String (Mapping.Dispatch_Id)),
                         Identities.Text_Value (JSON_String (Payload, "source_fingerprint")),
                         Identities.Text_Value (JSON_String (Payload, "policy_fingerprint")),
                         Identities.Text_Value (JSON_String (Payload, "toolchain_fingerprint")),
                         Identities.Number_Value (Interfaces.Unsigned_64 (Work.Baseline_Assessment_Run))]),
                       "verification contract fingerprint");
                     Read ("approval:" & To_String (Mapping.Authorization_Id), Storage.Approval_Record, Approval);
                     declare
                        Text : constant String := To_String (Approval.Payload);
                     begin
                        Require (Approval.Terminal and then To_String (Approval.State) = "APPROVED"
                          and then JSON_String (Text, "quality_database_id") =
                            To_String (Work.Project.Quality_Database_Id)
                          and then JSON_Natural (Text, "quality_project_id") = Work.Project.Quality_Project_Id
                          and then JSON_String (Text, "canonical_path") = To_String (Work.Project.Canonical_Path)
                          and then JSON_String (Text, "plan_id") = To_String (Work.Improve_Plan_Id)
                          and then JSON_Natural (Text, "plan_revision") = Work.Improve_Revision
                          and then JSON_String (Text, "content_digest") = To_String (Work.Improve_Content_SHA256)
                          and then JSON_String (Text, "policy_digest") = To_String (Work.Effective_Policy_Digest)
                          and then JSON_String (Text, "action") = "publish"
                          and then JSON_String (Text, "approver") /= "", "exact approval fingerprint");
                     end;
                     Dispatch.Latest_Execution_Attempt
                       (Item.Database.all, To_String (Mapping.Dispatch_Id), Attempt_Number, Operation, Result);
                     Require (Result.Kind = Success and then Operation /= 0, "native attempt selection");
                     Read ("attempt:" & Ada.Strings.Fixed.Trim (Operation'Image, Ada.Strings.Both),
                           Storage.Attempt_Record, Attempt_Record);
                     Require (Attempt_Record.Terminal and then To_String (Attempt_Record.State) = "SATISFIED"
                       and then JSON_String (To_String (Attempt_Record.Payload), "dispatch_id") =
                         To_String (Mapping.Dispatch_Id)
                       and then JSON_Natural (To_String (Attempt_Record.Payload), "attempt_number") = Attempt_Number
                       and then JSON_String (To_String (Attempt_Record.Payload), "execution_identity") =
                         Dispatch.Operation_Name (Operation), "native execution identity");
                     Pin (To_String (Work.Work_Id), Storage.Work_Item_Record);
                     Pin ("active-dispatch:" & To_String (Work.Global_Remediation), Storage.Dispatch_Record);
                     Pin (To_String (Approval.Entity_Key), Storage.Approval_Record);
                     Pin (To_String (Attempt_Record.Entity_Key), Storage.Attempt_Record);
                     Pin (To_String (Verification.Entity_Key), Storage.Verification_Record);
                     if Attempt_Number > Maximum_References / 2 then
                        raise Release_Policy.Inventory_Limit_Error;
                     end if;
                     for Number in 1 .. Attempt_Number - 1 loop
                        declare
                           Earlier : constant Identities.Operation_Id := Identities.Operation_Identity
                             ("model-runner-execution", Identities.Execution_Identity
                               (To_String (Mapping.Dispatch_Id), Number));
                           Key : constant String := "attempt:" & Ada.Strings.Fixed.Trim
                             (Earlier'Image, Ada.Strings.Both);
                        begin
                           Read (Key, Storage.Attempt_Record, Value);
                           Require (Value.Terminal
                             and then JSON_Natural (To_String (Value.Payload), "attempt_number") = Number
                             and then JSON_String (To_String (Value.Payload), "dispatch_id") =
                               To_String (Mapping.Dispatch_Id)
                             and then JSON_String (To_String (Value.Payload), "execution_identity") =
                               Dispatch.Operation_Name (Earlier), "historical native attempt identity");
                           Pin (Key, Storage.Attempt_Record);
                           Pin_Journal (Earlier, "model-runner-execution");
                        end;
                     end loop;
                     Pin_Journal (Operation, "model-runner-execution");
                     Pin_Qualified_Integration (Work, Operation, To_String (Verification.Entity_Key));
                     Pin_Journal (Identities.Operation_Identity
                       ("improve-approval", To_String (Work.Work_Id)), "improve-exact-approval",
                       "improve-approval:" & To_String (Work.Improve_Plan_Id));
                     Pin_Journal (Identities.Operation_Identity
                       ("improve-publication", To_String (Work.Work_Id)), "improve-publication",
                       "improve-publication:" & To_String (Mapping.Dispatch_Id));
                     Pin_Journal (Identities.Operation_Identity
                       ("post-remediation-assessment", To_String (Work.Work_Id)), "authoritative-assessment",
                       "assessment:" & N (JSON_Natural (Payload, "assessment_run")), To_String (Work.Work_Id));
                     Pin_Journal (Identities.Operation_Identity
                       ("post-remediation-verification", To_String (Work.Work_Id)), "improve-task-verification");
                     Found := True;
                  end if;
               end if;
            end;
         end loop;
         Require (Found, "no verified remediation connects the candidate sources");
         Header :=
           (Internal_Id => 1, Kind => Storage.Release_Record, Entity_Key => To_Unbounded_String (Base),
            State => To_Unbounded_String ("RESOLVED"),
            Payload => To_Unbounded_String
              ("{""count"":" & N (Count) & ",""sha256"":" & Q
                (Identities.Canonical_Digest ([Identities.Text_Value (To_String (Hashes))])) & "}"),
            Terminal => True, Generation => 1);
         Storage.Put (Item.Database.all, Header, Result);
         Require (Result.Kind = Success);
      end Capture;
   begin
      Read (Source_Key (To_String (Candidate.Release_Id), Generation - 1), Storage.Release_Record, Previous);
      Read (Source_Key (To_String (Candidate.Release_Id), Generation), Storage.Release_Record, Current);
      if Generation = Candidate.Generation then
         Require (JSON_String (To_String (Current.Payload), "commit") = To_String (Candidate.Candidate_Commit)
           and then JSON_String (To_String (Current.Payload), "source") = To_String (Candidate.Source_Digest)
           and then JSON_String (To_String (Current.Payload), "policy") = To_String (Candidate.Policy_Digest)
           and then JSON_String (To_String (Current.Payload), "toolchain") = To_String (Candidate.Toolchain)
           and then JSON_String (To_String (Current.Payload), "config") = To_String (Candidate.Release_Config));
      end if;
      Require (Previous.Terminal and then Current.Terminal and then To_String (Previous.State) = "CANDIDATE"
        and then To_String (Current.State) = "CANDIDATE"
        and then JSON_String (To_String (Previous.Payload), "source") = To_String (Expected_Source)
        and then JSON_String (To_String (Previous.Payload), "commit") = To_String (Expected_Commit));
      Storage.Read (Item.Database.all, Base, Header, Result);
      if Result.Kind = Not_Found and then Create_Missing then Capture;
      else Require (Result.Kind = Success); end if;
      Require (Header.Terminal and then Header.Kind = Storage.Release_Record
        and then To_String (Header.State) = "RESOLVED");
      Count := JSON_Natural (To_String (Header.Payload), "count");
      Require (Count > 2 and then Count <= Maximum_References);
      if Count > Maximum_References - Total then raise Release_Policy.Inventory_Limit_Error; end if;
      Total := Total + Count;
      Hashes := Null_Unbounded_String;
      for Number in 1 .. Count loop
         Read (Base & ":" & N (Number), Storage.Release_Record, Reference);
         Require (Reference.Terminal and then To_String (Reference.State) = "REFERENCE");
         Read (JSON_String (To_String (Reference.Payload), "key"),
               Storage.Record_Kind'Value (JSON_String (To_String (Reference.Payload), "kind")), Value);
         Require (Record_Digest (Value) = JSON_String (To_String (Reference.Payload), "sha256"));
         Append (Hashes, Record_Digest (Reference));
         if Number > 1 then Append (Records, ","); end if;
         Append (Records, Reference.Payload);
         Append_Reference (Value);
      end loop;
      Require (JSON_String (To_String (Header.Payload), "sha256") =
               Identities.Canonical_Digest ([Identities.Text_Value (To_String (Hashes))]));
      if Generation > 2 then Append (Chain, ","); end if;
      Append (Chain, "{""generation"":" & N (Generation)
        & ",""from_commit"":" & Q (To_String (Expected_Commit))
        & ",""to_commit"":" & Q (JSON_String (To_String (Current.Payload), "commit"))
        & ",""from_source"":" & Q (To_String (Expected_Source))
        & ",""to_source"":" & Q (JSON_String (To_String (Current.Payload), "source"))
        & ",""records"": [" & To_String (Records) & "]}");
      Expected_Source := To_Unbounded_String (JSON_String (To_String (Current.Payload), "source"));
      Expected_Commit := To_Unbounded_String (JSON_String (To_String (Current.Payload), "commit"));
   end Resolve_Edge;
   Initial : Storage.Stored_Entity;
begin
   References := (others => <>);
   Chain := To_Unbounded_String ("[");
   if Candidate.Generation > 128 then raise Release_Policy.Inventory_Limit_Error; end if;
   if Candidate.Generation = 1 then
      References := (To_Unbounded_String ("not-required:no-remediation"),
                     To_Unbounded_String ("not-required:no-agent-execution"), Null_Unbounded_String,
                     To_Unbounded_String ("not-required:measurement-only"));
   else
      Read (Source_Key (To_String (Candidate.Release_Id), 1), Storage.Release_Record, Initial);
      Expected_Source := To_Unbounded_String (JSON_String (To_String (Initial.Payload), "source"));
      Expected_Commit := To_Unbounded_String (JSON_String (To_String (Initial.Payload), "commit"));
      for Generation in 2 .. Candidate.Generation loop Resolve_Edge (Generation); end loop;
      Require (Expected_Source = Candidate.Source_Digest and then Expected_Commit = Candidate.Candidate_Commit);
   end if;
   Append (Chain, "]");
   Result := Make_Result (Success);
exception
   when Release_Policy.Inventory_Limit_Error =>
      Chain := Null_Unbounded_String;
      Result := Make_Result
        (Resource_Limit, "remediation evidence inventory limit exceeded", "qm.release.provenance-limit");
   when Error : others =>
      Chain := Null_Unbounded_String;
      Result := Make_Result
        (Integrity_Error, "missing, corrupt or unbound remediation evidence: "
         & Ada.Exceptions.Exception_Message (Error), "qm.release.provenance");
end Resolve_Provenance;
