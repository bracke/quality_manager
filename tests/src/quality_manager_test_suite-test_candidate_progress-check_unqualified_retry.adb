separate (Quality_Manager_Test_Suite.Test_Candidate_Progress)
procedure Check_Unqualified_Retry is
   package S renames Quality_Manager.Storage;
   Retry_Store : S.Store;
   Retry_Path : constant String := "/tmp/quality-manager-unqualified-retry.database";
   Retry_Work : S.Schema.Work_Item := Work;
   Retry_Mapping : S.Schema.Dispatch := Mapping;
   Original, Current, Proposed, Following : C.Evidence;
   Stored : S.Stored_Entity;
   Epoch : Interfaces.Unsigned_64 := 0;
   Revision : Interfaces.Unsigned_64 := 1;

   procedure Move (From, Target : Work_State) is
   begin
      S.Advance_Candidate
        (Retry_Store, Original, From, Target, Revision, "retry-owner", Epoch, Now,
         "retain the failed unexported observation and resume its existing bounded dispatch", Result);
      Assert (Result.Kind = Success, "unqualified retry transition: " & Message (Result));
      Revision := Revision + 1;
   end Move;

   procedure Check_Exported_Refusal is
      Exported_Work : S.Schema.Work_Item := Work;
      Exported_Mapping : S.Schema.Dispatch := Mapping;
      Exported, Retained : C.Evidence := Original;
      Binding : S.Stored_Entity;
   begin
      Exported_Work.Work_Id := To_Unbounded_String ("work:exported-retry");
      Exported_Work.Global_Remediation := To_Unbounded_String ("rem:exported-retry");
      Exported_Mapping.Dispatch_Id := To_Unbounded_String ("dispatch:exported-retry");
      Exported_Mapping.Work_Id := Exported_Work.Work_Id;
      Exported_Mapping.Logical_Remediation := Exported_Work.Global_Remediation;
      S.Records.Save (Retry_Store, Exported_Work, Result);
      Assert (Result.Kind = Success, "exported refusal work is retained");
      S.Records.Save (Retry_Store, Exported_Mapping, Result);
      Assert (Result.Kind = Success, "exported refusal publication is retained");
      S.Read (Retry_Store, To_String (Exported_Work.Work_Id), Binding, Result);
      Assert (Result.Kind = Success, "exported refusal work binding is readable");
      Exported.Work_Id := Exported_Work.Work_Id;
      Exported.Work_Digest := To_Unbounded_String (C.Work_Digest (To_String (Binding.Payload)));
      Exported.Candidate_Id := Digest ("exported-existing");
      Exported.Manifest_Digest := Digest ("manifest-existing");
      Exported.Request_Digest := Digest ("request-existing");
      Exported.Candidate_Source := To_Unbounded_String ("candidate-exported-source");
      S.Advance_Candidate
        (Retry_Store, Exported, Executing, Awaiting_Candidate, 1, "retry-owner", Epoch, Now,
         "observe an already exported candidate", Result);
      Assert (Result.Kind = Success, "exported observation is persisted");
      S.Advance_Candidate
        (Retry_Store, Exported, Awaiting_Candidate, Blocked, 2, "retry-owner", Epoch, Now,
         "retain the exported observation as blocked", Result);
      Assert (Result.Kind = Success, "exported observation can be blocked safely");
      S.Advance_Candidate
        (Retry_Store, Exported, Blocked, Queued, 3, "retry-owner", Epoch, Now,
         "refuse retirement of exported evidence", Result);
      Assert (Result.Kind = Not_Ready, "exported evidence cannot use unexported observation retirement");
      S.Read_Candidate (Retry_Store, To_String (Exported_Work.Work_Id), Retained, Result);
      Assert (Result.Kind = Success and then C.Encode (Retained) = C.Encode (Exported),
              "retirement refusal preserves the established exported subject");
   end Check_Exported_Refusal;
begin
   if Ada.Directories.Exists (Retry_Path) then Ada.Directories.Delete_File (Retry_Path); end if;
   S.Open (Retry_Store, Retry_Path, True, Result);
   Assert (Result.Kind = Success, "isolated retry store opens");
   Retry_Work.Work_Id := To_Unbounded_String ("work:unqualified-retry");
   Retry_Work.Global_Remediation := To_Unbounded_String ("rem:unqualified-retry");
   Retry_Mapping.Dispatch_Id := To_Unbounded_String ("dispatch:unqualified-retry");
   Retry_Mapping.Work_Id := Retry_Work.Work_Id;
   Retry_Mapping.Logical_Remediation := Retry_Work.Global_Remediation;
   S.Records.Save (Retry_Store, Retry_Work, Result);
   Assert (Result.Kind = Success, "same remediation contract is persisted for retry");
   S.Records.Save (Retry_Store, Retry_Mapping, Result);
   Assert (Result.Kind = Success, "same published dispatch is persisted for retry");
   S.Read (Retry_Store, To_String (Retry_Work.Work_Id), Stored, Result);
   Assert (Result.Kind = Success, "read exact original work binding");
   Original.Work_Id := Retry_Work.Work_Id;
   Original.Work_Digest := To_Unbounded_String (C.Work_Digest (To_String (Stored.Payload)));
   Original.Native :=
     (Project_Id => To_Unbounded_String ("native-project"), Task_Id => Retry_Mapping.Native_Task_Id,
      Task_Revision => To_Unbounded_String ("revision-1"), Operation_Id => To_Unbounded_String ("retry-operation-1"),
      Source_Fingerprint => To_Unbounded_String ("native-source"),
      Execution_Policy => To_Unbounded_String ("native-policy"),
      Generation => 1, Workspace_Id => To_Unbounded_String ("WS-001"),
      Invocation_Id => To_Unbounded_String ("INV-001"));
   S.Acquire_Exclusive_Lease
     (Retry_Store, Resource ("project-execution:"), "retry-owner", Now, Now + 3_600, Epoch, Result);
   Assert (Result.Kind = Success, "retry owns the exact project fence");
   Move (Executing, Awaiting_Candidate);
   Move (Awaiting_Candidate, Blocked);
   S.Advance_Candidate
     (Retry_Store, Original, Blocked, Queued, Revision, "other-owner", Epoch, Now, "wrong owner", Result);
   Assert (Result.Kind = Authorization_Required, "retirement cannot bypass the project owner");
   S.Advance_Candidate
     (Retry_Store, Original, Blocked, Queued, Revision, "retry-owner", Epoch + 1, Now, "wrong epoch", Result);
   Assert (Result.Kind = Authorization_Required, "retirement cannot bypass the exact project epoch");
   Proposed := Original;
   Proposed.Native.Invocation_Id := To_Unbounded_String ("INV-SUBSTITUTED");
   S.Advance_Candidate
     (Retry_Store, Proposed, Blocked, Queued, Revision, "retry-owner", Epoch, Now, "changed invocation", Result);
   Assert (Result.Kind = Integrity_Error, "retirement cannot replace the original invocation");
   Proposed := Original;
   Proposed.Candidate_Id := Digest ("exported-subject");
   S.Advance_Candidate
     (Retry_Store, Proposed, Blocked, Queued, Revision, "retry-owner", Epoch, Now, "exported candidate", Result);
   Assert (Result.Kind = Not_Ready, "retirement cannot acquire new exported evidence");
   Move (Blocked, Queued);
   S.Read_Candidate (Retry_Store, To_String (Retry_Work.Work_Id), Current, Result);
   Assert (Result.Kind = Not_Found,
           "a failed unexported observation remains active and prevents the remaining bounded retry");
   S.Read_Retired_Candidate
     (Retry_Store, To_String (Retry_Work.Work_Id), C.Subject_Digest (Original), Current, Result);
   Assert (Result.Kind = Success and then C.Encode (Current) = C.Encode (Original),
           "retired observation bytes and original invocation remain independently readable");
   S.Transition_Work
     (Retry_Store, To_String (Retry_Work.Work_Id), Queued, Executing, "retry-start",
      "begin the remaining attempt without changing its published contract", "retry-operation-2", Result);
   Assert (Result.Kind = Success, "the existing dispatch can start its next counted attempt");
   Following := Original;
   Following.Native.Generation := 2;
   Following.Native.Workspace_Id := To_Unbounded_String ("WS-002");
   Following.Native.Invocation_Id := To_Unbounded_String ("INV-002");
   Following.Native.Operation_Id := To_Unbounded_String ("retry-operation-2");
   S.Advance_Candidate
     (Retry_Store, Following, Executing, Awaiting_Candidate, Revision + 1, "retry-owner", Epoch, Now,
      "observe the next distinct execution under the same remediation contract", Result);
   Assert (Result.Kind = Success, "the distinct next execution can own a fresh active candidate");
   S.Advance_Candidate
     (Retry_Store, Original, Blocked, Queued, 3, "retry-owner", Epoch, Now,
      "retain the failed unexported observation and resume its existing bounded dispatch", Result);
   Assert (Result.Kind = Success, "exact retirement replay returns its immutable committed result");
   S.Read_Candidate (Retry_Store, To_String (Retry_Work.Work_Id), Current, Result);
   Assert (Result.Kind = Success and then C.Encode (Current) = C.Encode (Following),
           "old retirement replay cannot retire or replace the new active execution");
   Check_Exported_Refusal;
   S.Close (Retry_Store, Result);
   S.Open (Retry_Store, Retry_Path, False, Result);
   Assert (Result.Kind = Success, "retry history reopens read-only");
   S.Read_Retired_Candidate
     (Retry_Store, To_String (Retry_Work.Work_Id), C.Subject_Digest (Original), Current, Result);
   Assert (Result.Kind = Success and then C.Encode (Current) = C.Encode (Original),
           "restart preserves original retired execution evidence");
   S.Read_Retired_Candidate (Retry_Store, To_String (Retry_Work.Work_Id), "bad", Current, Result);
   Assert (Result.Kind = Invalid_Request and then Length (Current.Work_Id) = 0,
           "malformed historical identity refuses without evidence");
   S.Read_Retired_Candidate
     (Retry_Store, To_String (Retry_Work.Work_Id), To_String (Digest ("different-subject")), Current, Result);
   Assert (Result.Kind = Not_Found, "historical identity cannot substitute another native execution");
   S.Close (Retry_Store, Result);
   Assert (Result.Kind = Success, "isolated retry store closes");
end Check_Unqualified_Retry;
