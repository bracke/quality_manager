with Quality_Manager.Storage.Corrections;
with Quality_Manager.Compiler_Diagnostics;
with Quality_Manager.Dispatch;
with Quality_Manager.Qualification;

separate (Quality_Manager_Test_Suite.Test_Candidate_Progress)
procedure Check_Correction (Budget : Positive; Regression, Compilation : Boolean := False) is
   package S renames Quality_Manager.Storage;
   package R renames S.Corrections;
   package D renames Quality_Manager.Dispatch;
   package I renames Quality_Manager.Identities;
   package Q renames Quality_Manager.Qualification;
   use type R.Reason;
   Local : S.Store;
   Name : constant String := "/tmp/quality-manager-repair" & Budget'Image & ".database";
   Key : constant String := To_String (Work.Work_Id);
   Op : I.Operation_Id;
   Attempt : Positive;
   Epoch : Interfaces.Unsigned_64 := 0;
   Revision : Interfaces.Unsigned_64 := 1;
   Stored : S.Stored_Entity;
   Subject, Previous : C.Evidence;
   Gates : Q.Witness_Set;
   Calls : Natural := 0;
   First_Id : Unbounded_String;
   procedure Move_Correction (From, Target : Work_State) is
   begin
      S.Advance_Candidate (Local, Subject, From, Target, Revision, "repair-owner", Epoch, Now, "setup", Result);
      Assert (Result.Kind = Success, "repair fixture " & Message (Result));
      Revision := Revision + 1;
   end Move_Correction;
   procedure Reset
     (Job : S.Schema.Work_Item; Candidate : C.Evidence; Why : R.Reason; Id : String; Status : out Operation_Result) is
   begin
      Assert (Job.Work_Id = Key and then C.Encode (Candidate) = C.Encode (Subject)
              and then Why = (if Compilation then R.Compilation
                              elsif Regression then R.Introduced_Regression else R.Missed_Target)
              and then Id'Length = 64, "reset exact rejected subject");
      Calls := Calls + 1;
      if Calls = 1 then
         First_Id := To_Unbounded_String (Id);
         Status := Make_Result (Interrupted, "simulated loss of native acknowledgement");
      else
         Assert (First_Id = Id, "restart retains native idempotency key");
         Status := Make_Result (Success);
      end if;
   end Reset;
begin
   if Ada.Directories.Exists (Name) then Ada.Directories.Delete_File (Name); end if;
   S.Open (Local, Name, True, Result);
   S.Records.Save (Local, Work, Result);
   Assert (Result.Kind = Success, "repair work");
   S.Records.Save (Local, Mapping, Result);
   Assert (Result.Kind = Success, "repair dispatch");
   D.Next_Execution_Attempt (Local, To_String (Mapping.Dispatch_Id), Attempt, Op, Result);
   Assert (Result.Kind = Success and then Attempt = 1, "initial execution");
   S.Records.Save (Local, S.Schema.Attempt'
     (I.Attempt_Id (Op), Attempt, Mapping.Dispatch_Id, To_Unbounded_String (D.Operation_Name (Op)),
      0, 0, 60, Satisfied), Result);
   Assert (Result.Kind = Success, "count initial execution");
   S.Read (Local, Key, Stored, Result);
   Subject.Work_Id := Work.Work_Id;
   Subject.Work_Digest := To_Unbounded_String (C.Work_Digest (To_String (Stored.Payload)));
   Subject.Native := Value.Native;
   Subject.Native.Operation_Id := To_Unbounded_String (D.Operation_Name (Op));
   S.Acquire_Exclusive_Lease
     (Local, Resource ("project-execution:"), "repair-owner", Now,
      (if Regression then Interfaces.Unsigned_64 (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)) + 2
       else Now + 900), Epoch, Result);
   Move_Correction (Executing, Awaiting_Candidate);
   Subject.Candidate_Id := Digest ("rejected");
   Subject.Manifest_Digest := Digest ("manifest");
   Subject.Request_Digest := Digest ("request");
   Subject.Candidate_Source := Digest ("source");
   Move_Correction (Awaiting_Candidate, Candidate_Assessing);
   if Compilation then
      declare
         package CD renames Quality_Manager.Compiler_Diagnostics;
         Failure : constant CD.Report := CD.Inspect
           (Subject, "demo.adb", True, True, 4, "demo.adb:2:4: error: ""Helper"" is undefined");
         Saved : aliased S.Candidate_Fence;
      begin
         Subject.Manifest_Digest := Digest ("changed");
         R.Reject_Compilation (Local, Subject, Failure, Budget, Result);
         Assert (Result.Kind /= Success, "compiler report belongs to the exact export");
         Subject.Manifest_Digest := Digest ("manifest");
         R.Reject_Compilation (Local, Subject, Failure, Budget, Result);
         declare
            Status : Operation_Result;
         begin
            S.Read_Candidate (Local, Key, Previous, Status, Saved'Access);
            Assert (Status.Kind = Success and then CD.Detail (Failure) /= ""
                    and then R.Compilation_Detail (Saved, Previous) = CD.Detail (Failure),
                    "durable compiler evidence before assessment");
         end;
      end;
   else
      Subject.Assessment_Run := 123;
      if Regression then
         Move_Correction (Candidate_Assessing, Candidate_Verifying);
      else
         Subject.Request_Digest := Digest ("successor after input drift");
         Subject.Candidate_Source := Digest ("substitution");
         S.Advance_Candidate
           (Local, Subject, Candidate_Assessing, Candidate_Verifying, Revision, "repair-owner", Epoch,
            Now, "remeasure", Result, New_Measurement => True);
         Assert (Result.Kind /= Success, "replacement cannot change candidate source");
         Subject.Candidate_Source := Digest ("source");
         Subject.Assessment_Run := 0;
         S.Advance_Candidate
           (Local, Subject, Candidate_Assessing, Candidate_Verifying, Revision, "repair-owner", Epoch,
            Now, "remeasure", Result, New_Measurement => True);
         Assert (Result.Kind /= Success, "replacement requires completed measurement");
         Subject.Assessment_Run := 123;
         S.Advance_Candidate
           (Local, Subject, Candidate_Assessing, Candidate_Verifying, Revision, "repair-owner", Epoch,
            Now, "remeasure", Result, New_Measurement => True);
         Assert (Result.Kind = Success, "recovered pending measurement " & Message (Result));
         Revision := Revision + 1;
      end if;
      if Regression then
         declare
            Saved : aliased S.Candidate_Fence;
            procedure Restart (Owner : String; At_Time : Interfaces.Unsigned_64) is
            begin
               S.Advance_Candidate
                 (Local, Subject, Candidate_Verifying, Candidate_Verifying, Revision, Owner, Epoch + 1,
                  At_Time, "restart verification", Result, Restart_Verification => True);
            end Restart;
         begin
            Restart ("repair-owner", Now + 3_600);
            Assert (Result.Kind /= Success, "caller time cannot expire a live lease");
            delay 2.2;
            Restart ("wrong-owner", Now);
            Assert (Result.Kind /= Success, "another owner cannot replace the verification lease");
            Subject.Assessment_Run := 124;
            Restart ("repair-owner", Now);
            Assert (Result.Kind /= Success, "recovery cannot change the measured subject");
            Subject.Assessment_Run := 123;
            Restart ("repair-owner", Now);
            Assert (Result.Kind = Success, "expired verification recovery " & Message (Result));
            Revision := Revision + 1;
            Epoch := Epoch + 1;
            S.Read_Candidate (Local, Key, Previous, Result, Saved'Access);
            Assert (Result.Kind = Success and then Saved.Generation = Epoch
                    and then C.Encode (Previous) = C.Encode (Subject), "new epoch records identical evidence");
            Restart ("repair-owner", Now);
            Assert (Result.Kind /= Success, "fresh ownership cannot be replaced");
            Subject.Assessment_Run := 124;
            Subject.Request_Digest := Digest ("updated dependencies");
            Subject.Manifest_Digest := Digest ("substitution");
            S.Advance_Candidate
              (Local, Subject, Candidate_Verifying, Candidate_Verifying, Revision, "repair-owner", Epoch,
               Now, "remeasure", Result, New_Measurement => True);
            Assert (Result.Kind /= Success, "remeasurement cannot change candidate manifest");
            Subject.Manifest_Digest := Previous.Manifest_Digest;
            S.Advance_Candidate
              (Local, Subject, Candidate_Verifying, Candidate_Verifying, Revision, "repair-owner", Epoch,
               Now, "remeasure", Result, New_Measurement => True);
            Assert (Result.Kind = Success, "new assessment of the same subject " & Message (Result));
            Revision := Revision + 1;
            S.Advance_Candidate
              (Local, Previous, Candidate_Verifying, Candidate_Verifying, Revision, "repair-owner", Epoch,
               Now, "rollback", Result, New_Measurement => True);
            Assert (Result.Kind /= Success, "old measurement cannot replace a newer assessment");
         end;
      end if;
      Subject.Preliminary_Report := "preliminary-candidate-sha256-v1:" & Digest ("preliminary");
      for Gate in Q.Gate_Kind loop
         Gates (Gate) :=
           (1, Q.Expected_Producer (Gate), Q.Satisfied, To_Unbounded_String (C.Qualification_Binding (Subject)),
            To_Unbounded_String (Q.Policy_Binding ("policy", "")), Subject.Preliminary_Report, Digest ("report"),
            Now, Now + 600);
      end loop;
      Gates (Q.Target).State := Q.Rejected;
      Gates (Q.Regression).State := Q.Unresolved;
      R.Reject (Local, Subject, Gates, Budget, Result);
      Assert (Result.Kind = Not_Ready, "missing regression evidence cannot trigger correction");
      Gates (Q.Regression).State := Q.Satisfied;
      Gates (Q.Target).Producer := Q.Coding_Model;
      R.Reject (Local, Subject, Gates, Budget, Result);
      Assert (Result.Kind = Not_Ready, "self-reported failure cannot trigger reset");
      Gates (Q.Target).Producer := Q.Improve_Acceptance;
      S.Advance_Candidate (Local, Subject, Candidate_Verifying, Blocked, Revision,
                           "repair-owner", Epoch, Now, "repair-v1:forged", Result);
      Assert (Result.Kind = Authorization_Required, "generic progress cannot forge repair intent");
      Gates (Q.Scope).State := Q.Rejected;
      R.Reject (Local, Subject, Gates, Budget, Result);
      Assert (Result.Kind /= Success, "out-of-scope change cannot trigger retry");
      Gates (Q.Scope).State := Q.Satisfied;
      Gates (Q.Target).Valid_Until := Now;
      R.Reject (Local, Subject, Gates, Budget, Result);
      Assert (Result.Kind /= Success, "expired target cannot trigger retry");
      Gates (Q.Target).Valid_Until := Now + 600;
      if Regression then
         Subject.Target_Satisfied := True;
         Gates (Q.Target).State := Q.Satisfied;
         for Gate in Q.Gate_Kind loop
            Gates (Gate).Subject_Digest := To_Unbounded_String (C.Qualification_Binding (Subject));
         end loop;
         R.Reject (Local, Subject, Gates, Budget, Result);
         Assert (Result.Kind = Invalid_Request, "a passing assessment cannot trigger repair");
         Gates (Q.Regression).State := Q.Rejected;
      end if;
      R.Reject (Local, Subject, Gates, Budget, Result);
   end if;
   if Budget = 1 then
      Assert (Result.Kind = Resource_Limit, "stop at the persistent execution limit " & Message (Result));
      R.Resume (Local, Key, Budget, Reset'Access, Result);
      Assert (Result.Kind /= Success and then Calls = 0, "no native reset after exhaustion");
      S.Read (Local, Key, Stored, Result);
      Assert (Stored.State = Needs_Intervention'Image, "exhaustion visible to operator");
      R.Renew (Local, Key, 2, Result);
      Assert (Result.Kind /= Success, "wrong attempt boundary cannot renew");
      R.Renew (Local, Key, 1, Result);
      Assert (Result.Kind = Success, "renew exact exhausted correction " & Message (Result));
      R.Renew (Local, Key, 1, Result);
      Assert (Result.Kind /= Success, "cannot renew twice");
      R.Resume (Local, Key, Budget, Reset'Access, Result);
      Assert (Result.Kind /= Success and then Calls = 0, "old grant cannot execute after renewal");
      R.Resume (Local, Key, 2, Reset'Access, Result);
      Assert (Result.Kind = Interrupted, "new batch may correct the retained failure");
      R.Resume (Local, Key, 2, Reset'Access, Result);
      Assert (Result.Kind = Success and then Calls = 2, "resume renewed correction " & Message (Result));
      D.Next_Execution_Attempt (Local, To_String (Mapping.Dispatch_Id), Attempt, Op, Result);
      Assert (Result.Kind = Success and then Attempt = 2, "renewal never resets attempt history");
   else
      Assert (Result.Kind = Success, "record independent rejection " & Message (Result));
      R.Resume (Local, Key, Budget, Reset'Access, Result);
      Assert (Result.Kind = Interrupted, "interrupted correction remains resumable");
      S.Close (Local, Result);
      S.Open (Local, Name, True, Result);
      R.Resume (Local, Key, Budget, Reset'Access, Result);
      Assert (Result.Kind = Success and then Calls = 2, "resume rejected candidate " & Message (Result));
      S.Read_Retired_Candidate (Local, Key, C.Subject_Digest (Subject), Previous, Result);
      Assert (Result.Kind = Success and then C.Encode (Previous) = C.Encode (Subject), "preserve rejected evidence");
      S.Read (Local, Key, Stored, Result);
      Assert (Stored.State = Queued'Image, "retry the original publication");
      D.Next_Execution_Attempt (Local, To_String (Mapping.Dispatch_Id), Attempt, Op, Result);
      Assert (Result.Kind = Success and then Attempt = 2, "attempt count did not reset");
      S.Acquire_Exclusive_Lease (Local, Resource ("project-execution:"), "new-owner", Now, Now + 900, Epoch, Result);
      Assert (Result.Kind = Success, "next supervised job can acquire a fresh fence");
   end if;
   S.Close (Local, Result);
end Check_Correction;
