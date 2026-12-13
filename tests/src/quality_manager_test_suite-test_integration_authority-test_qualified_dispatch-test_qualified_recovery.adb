with Quality_Manager.Recovery_Contracts;
with Quality_Manager.Recovery_Contexts;

separate (Quality_Manager_Test_Suite.Test_Integration_Authority.Test_Qualified_Dispatch)
procedure Test_Qualified_Recovery
  (Local_Store : in out S.Store; Current : in out Quality_Manager.Candidates.Evidence) is
   package RC renames Quality_Manager.Recovery_Contracts;
   package Recovery_Contexts renames Quality_Manager.Recovery_Contexts;
   use Quality_Manager.Identities;
   Recovery_Context, Changed_Recovery : Recovery_Contexts.Context;
   Typed_Work : S.Schema.Work_Item;
   Verification : S.Schema.Verification;
   Snapshot, Failure_Row : S.Stored_Entity;
   Recovery_Reply, First_Reply, Retained, Application : Unbounded_String;
   Integration_Fence, Recovery_Fence : Interfaces.Unsigned_64 := 0;
   Project_Key : Unbounded_String;
   procedure Check_Authority_Service is separate;
   procedure Check_Dispatch is separate;
   procedure Check_Description is separate;

   procedure Advance (From, Target : Work_State) is
   begin
      S.Read (Local_Store, To_String (Current.Work_Id), Snapshot, Result);
      Check ("read recovery component work");
      S.Advance_Candidate
        (Local_Store, Current, From, Target, Snapshot.Generation, "recovery-component-owner", Integration_Fence, Now,
         "explicit simulated independent failed-verification witness; not production qualification", Result);
      Check ("advance recovery component " & Target'Image);
   end Advance;

   procedure Prepare (Value : Recovery_Contexts.Context; Expected : Result_Kind := Success) is
   begin
      S.Prepare_Qualified_Recovery (Local_Store, Recovery_Contexts.Encode (Value), Now, Result);
      Check ("prepare separate recovery context", Expected);
   end Prepare;

   procedure Authorize (At_Time : Interfaces.Unsigned_64 := Now; Expected : Result_Kind := Success) is
   begin
      S.Authorize_Qualified_Recovery
        (Local_Store, RC.Encode_Request (Recovery_Context.Native), At_Time, Recovery_Reply, Result);
      Check ("authorize separately qualified recovery expecting " & Expected'Image, Expected);
      Assert ((Length (Recovery_Reply) > 0) = (Expected = Success), "recovery refuses without leaking prior authority");
   end Authorize;
begin
   S.Decoding.Read_Work (Local_Store, To_String (Current.Work_Id), Typed_Work, Result);
   Check ("read applied candidate for simulated recovery");
   Project_Key := To_Unbounded_String (Canonical_Digest
     ([Text_Value (To_String (Typed_Work.Project.Quality_Database_Id)),
       Number_Value (Interfaces.Unsigned_64 (Typed_Work.Project.Quality_Project_Id)),
       Text_Value (To_String (Typed_Work.Project.Canonical_Path))]));
   S.Acquire_Exclusive_Lease
     (Local_Store, "project-integration:" & To_String (Project_Key), "recovery-component-owner", Now, Now + 600,
      Integration_Fence, Result);
   Check ("acquire independent registered-source verification fence");
   Advance (Awaiting_Assessment, Verifying);
   Verification :=
     (Composite_Key => Digest ("explicitly simulated recovery negative verification"), Work_Id => Current.Work_Id,
      Assessment => (Typed_Work.Project, 99), Contract_Digest => Digest ("simulated recovery verification contract"),
      Native_Result => To_Unbounded_String ("COMPLETED_STATE"), Improve_Result => To_Unbounded_String ("unresolved"),
      Regression_Result => To_Unbounded_String (" 1"), Candidate_Revision => Current.Integrated_Native_Source,
      Source_Fingerprint => Current.Candidate_Source, Policy_Fingerprint => Typed_Work.Effective_Policy_Digest,
      Toolchain_Fingerprint => To_Unbounded_String ("simulated independent toolchain"));
   S.Records.Save (Local_Store, Verification, Result);
   Check ("retain exact simulated independent failed verification");
   Current.Final_Verification := To_Unbounded_String ("verification:" & To_String (Verification.Composite_Key));
   Advance (Verifying, Integration_Recovery);
   S.Read (Local_Store, To_String (Current.Final_Verification), Failure_Row, Result);
   Check ("resolve exact failed verification row");
   S.Decoding.Decode_Verification (Failure_Row, Verification, Result);
   Check ("decode exact independent verification");
   Assert (Verification.Work_Id = Current.Work_Id and then Verification.Source_Fingerprint = Current.Candidate_Source,
           "failed verification retains the separate Ada Quality source identity");
   Recovery_Context.Work_Id := Current.Work_Id;
   Recovery_Context.Recovery_Approval := To_Unbounded_String ("separate-recovery-component-approval");
   Recovery_Context.Global_Policy := Context.Global_Policy;
   Recovery_Context.Project_Policy := Context.Project_Policy;
   for Field in RC.Binding_Field loop
      Recovery_Context.Native (Field) := To_Unbounded_String ("independently-captured-" & RC.Field_Name (Field));
   end loop;
   declare
      type Pair is record
         Recovery : RC.Binding_Field;
         Integration : C.Binding_Field;
      end record;
      Shared : constant array (Positive range <>) of Pair :=
        [(RC.Execution_Operation, C.Execution_Operation), (RC.Integration_Operation, C.Integration_Operation),
         (RC.Generation, C.Generation), (RC.Invocation, C.Invocation), (RC.Project, C.Project),
         (RC.Project_Directory, C.Project_Directory), (RC.Task_Id, C.Task_Id), (RC.Task_Revision, C.Task_Revision),
         (RC.Workspace, C.Workspace), (RC.Issuer, C.Issuer), (RC.Verifier_SHA256, C.Verifier_SHA256),
         (RC.Coordinator_Policy, C.Coordinator_Policy)];
   begin
      for Member of Shared loop
         Recovery_Context.Native (Member.Recovery) := Context.Native (Member.Integration);
      end loop;
   end;
   S.Read_Integration_Outcome (Local_Store, To_String (Current.Integration_Operation), Application, Result);
   Check ("resolve independently retained original native application outcome");
   declare
      Raw : constant String := To_String (Application);
   begin
      Recovery_Context.Native (RC.Integration_Outcome_SHA256) := To_Unbounded_String (GNAT.SHA256.Digest
        (if Raw (Raw'Last) = ASCII.LF then Raw (Raw'First .. Raw'Last - 1) else Raw));
   end;
   Recovery_Context.Native (RC.Integration_Request) := To_Unbounded_String (C.Canonical_Binding (Context.Native));
   Recovery_Context.Native (RC.Integration_Request_SHA256) := To_Unbounded_String (C.Request_Digest (Context.Native));
   Recovery_Context.Native (RC.Integrated_Source) := Current.Integrated_Native_Source;
   Recovery_Context.Native (RC.Recovery_Operation) := To_Unbounded_String ("recovery-component-operation");
   Recovery_Context.Native (RC.Preimage_SHA256) := Digest ("explicitly simulated native original-file receipt");
   Recovery_Context.Native (RC.Failure_Id) := Current.Final_Verification;
   Recovery_Context.Native (RC.Failure_SHA256) :=
     To_Unbounded_String (GNAT.SHA256.Digest (To_String (Failure_Row.Payload)));
   Recovery_Context.Native (RC.Lease_Resource) := To_Unbounded_String ("project-recovery:" & To_String (Project_Key));
   Recovery_Context.Native (RC.Lease_Owner) := To_Unbounded_String ("recovery-component-owner");
   S.Acquire_Exclusive_Lease
     (Local_Store, To_String (Recovery_Context.Native (RC.Lease_Resource)), "recovery-component-owner", Now, Now + 600,
      Recovery_Fence, Result);
   Check ("acquire separately named recovery fence");
   Recovery_Context.Native (RC.Fence) := To_Unbounded_String
     (Ada.Strings.Fixed.Trim (Recovery_Fence'Image, Ada.Strings.Both));
   Check_Description;
   Authorize (Expected => Not_Found);
   Changed_Recovery := Recovery_Context;
   Changed_Recovery.Recovery_Approval := Context.Integration_Approval;
   Prepare (Changed_Recovery, Authorization_Required);
   Changed_Recovery := Recovery_Context;
   Changed_Recovery.Native (RC.Failure_SHA256) := Digest ("substituted failure witness");
   Prepare (Changed_Recovery, Integrity_Error);
   Changed_Recovery := Recovery_Context;
   Changed_Recovery.Native (RC.Integrated_Source) := To_Unbounded_String ("substituted native applied source");
   Prepare (Changed_Recovery, Integrity_Error);
   Changed_Recovery := Recovery_Context;
   Changed_Recovery.Native (RC.Integration_Outcome_SHA256) := Digest ("substituted native outcome");
   Prepare (Changed_Recovery, Integrity_Error);
   Changed_Recovery := Recovery_Context;
   Changed_Recovery.Native (RC.Lease_Resource) := Context.Native (C.Lease_Resource);
   Prepare (Changed_Recovery, Authorization_Required);
   Approval :=
     (Approval_Id => Recovery_Context.Recovery_Approval, Project => Typed_Work.Project,
      Plan_Id => Typed_Work.Improve_Plan_Id, Plan_Revision => Positive (Typed_Work.Improve_Revision),
      Content_Digest => To_Unbounded_String (RC.Request_Digest (Recovery_Context.Native)),
      Authorized_Action => To_Unbounded_String ("qualified-recovery-v1"),
      Policy_Digest => R.Effective_Policy (Context.Global_Policy, Context.Project_Policy).Digest,
      Approver => To_Unbounded_String ("operator:separate-recovery-component-fixture"),
      Created_At => Now, Expires_At => Now + 600);
   S.Records.Save (Local_Store, Approval, Result);
   Check ("retain separate explicit recovery grant");
   Prepare (Recovery_Context);
   Prepare (Recovery_Context);
   S.Read_Recovery_Context
     (Local_Store, To_String (Recovery_Context.Native (RC.Recovery_Operation)), Retained, Result);
   Check ("read immutable prepared recovery context");
   Assert (To_String (Retained) = Recovery_Contexts.Encode (Recovery_Context), "prepared recovery context is exact");
   S.Read_Work_Recovery_Context (Local_Store, To_String (Current.Work_Id), Retained, Result);
   Check ("resolve the sole prepared recovery for the exact failed work");
   Assert (To_String (Retained) = Recovery_Contexts.Encode (Recovery_Context),
           "work recovery lookup retains exact context");
   Authorize;
   First_Reply := Recovery_Reply;
   Authorize;
   Assert (Recovery_Reply = First_Reply, "exact recovery authority replay never renews its deadline");
   Check_Authority_Service;
   Check_Dispatch;
   S.Read (Local_Store, To_String (Current.Work_Id), Snapshot, Result);
   Check ("authority leaves failed work unchanged");
   Assert (To_String (Snapshot.State) = Integration_Recovery'Image,
           "issuing recovery authority cannot certify remediation success");
   declare
      Document : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse (To_String (First_Reply), Document, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "inspect the unchanged independently issued recovery deadline");
      Authorize
        (Interfaces.Unsigned_64'Value (Document.As_String (Document.Member (Document.Root, "expires_at"))),
         Stale_Evidence);
   end;
   S.Put
     (Local_Store, (Kind => S.Event_Record,
                   Entity_Key => To_Unbounded_String
                     ("approval-rejection:" & To_String (Recovery_Context.Recovery_Approval)),
                   State => To_Unbounded_String ("REJECTED"), Payload => To_Unbounded_String ("revoked recovery grant"),
                   Terminal => True, Generation => 1, others => <>), Result);
   Check ("retain independent recovery grant revocation");
   Authorize (Expected => Authorization_Required);
end Test_Qualified_Recovery;
