with QM_Qualified_Adapter_Fixture;

separate (Quality_Manager_Test_Suite.Test_Protected_Resources)
procedure Check_Observed_Preliminary is
   package S renames Quality_Manager.Storage;
   Observed : C.Evidence := Candidate;
   Retained : C.Evidence;
   Decision : P.Decision;
   Observed_Grant : S.Schema.Approval := Approval;
   Observed_Grants : P.Approval_Ids := Grants;
   Expected_Request : Unbounded_String;
   Wrong : C.Evidence;
   Before : Unbounded_String;

   procedure Check_Retained_Conclusion is
      Copy_Path : constant String := Path & ".observed-copy";
      Local_Store : S.Store;
      Context : Quality_Manager.Integration_Contexts.Context;
      Known : C.Evidence := Observed;
      Snapshot : S.Stored_Entity;
   begin
      --  A closed database copy is a component fixture, never backup or recovery qualification.
      S.Close (Store, Result);
      Assert (Result.Kind = Success, "close protection fixture before isolated conclusion case");
      if Ada.Directories.Exists (Copy_Path) then Ada.Directories.Delete_File (Copy_Path); end if;
      Ada.Directories.Copy_File (Path, Copy_Path);
      S.Open (Local_Store, Copy_Path, True, Result);
      Assert (Result.Kind = Success, "open isolated observed conclusion fixture");
      QM_Qualified_Adapter_Fixture.Qualify
        (Local_Store, Known, To_Unbounded_String ("protection-owner"), Fence, Now + 1_000, Context, Result);
      Assert (Result.Kind = Success, "retain explicitly simulated complete component qualification: "
              & Result.Kind'Image & " " & Message (Result));
      S.Read (Local_Store, To_String (Work.Work_Id), Snapshot, Result);
      Assert (Result.Kind = Success, "read isolated work generation");
      S.Advance_Candidate
        (Local_Store, Known, Candidate_Verifying, Candidate_Qualified, Snapshot.Generation,
         "protection-owner", Fence, Now + 1_000, "simulated qualification for conclusion immutability test", Result);
      Assert (Result.Kind = Success, "persist preliminary conclusion with its qualified transition");
      for Invalid in 1 .. 2 loop
         Wrong := Known;
         if Invalid = 1 then
            Wrong.Preliminary_Report := To_Unbounded_String
              ("preliminary-candidate-sha256-v1:" & To_String (Digest ("replacement-report")));
         else
            Wrong.Target_Satisfied := False;
         end if;
         P.Decide_Observed (Local_Store, To_String (Work.Work_Id), Wrong, Baseline, Proposed, Global, Local,
                            Observed_Grants, Now + 1_000, Decision, Result);
         Assert (Result.Kind = Stale_Evidence and then not Decision.Approved,
                 "observed protection replaced a retained preliminary conclusion");
      end loop;
      S.Close (Local_Store, Result);
      Assert (Result.Kind = Success, "close isolated conclusion fixture");
      S.Open (Store, Path, True, Result);
      Assert (Result.Kind = Success, "reopen unchanged original protection fixture");
   end Check_Retained_Conclusion;
begin
   S.Read_Candidate (Store, To_String (Work.Work_Id), Retained, Result);
   Assert (Result.Kind = Success and then Length (Retained.Preliminary_Report) = 0,
           "owner preliminary observation is not retained before complete qualification");
   Observed.Preliminary_Report := To_Unbounded_String
     ("preliminary-candidate-sha256-v1:" & To_String (Digest ("simulated-owner-observation")));
   Observed.Target_Satisfied := True;
   P.Assess (Work, Observed, Baseline, Proposed, Global, Local, Decision, Result);
   Assert (Result.Kind = Success, "assess exact observed preliminary subject");
   Expected_Request := Decision.Request_Digest;
   Assert (Expected_Request /= Prior.Request_Digest,
           "preliminary observation must bind the exact protection approval subject");
   Observed_Grant.Approval_Id := To_Unbounded_String ("protection-observed-preliminary-grant");
   Observed_Grant.Content_Digest := Expected_Request;
   S.Records.Save (Store, Observed_Grant, Result);
   Assert (Result.Kind = Success, "retain explicitly simulated operator grant for observed owner subject");
   Observed_Grants (Modify_Test_Integrity) := Observed_Grant.Approval_Id;
   Before := To_Unbounded_String (C.Encode (Retained));
   P.Decide_Observed (Store, To_String (Work.Work_Id), Observed, Baseline, Proposed, Global, Local,
                      Observed_Grants, Now + 1_000, Decision, Result);
   Assert (Result.Kind = Success and then Decision.Approved and then Decision.Request_Digest = Expected_Request,
           "protection must support owner preliminary evidence before its qualified transition: "
           & Result.Kind'Image & " " & Message (Result));
   S.Read_Candidate (Store, To_String (Work.Work_Id), Retained, Result);
   Assert (Result.Kind = Success and then C.Encode (Retained) = Before,
           "observed protection cannot persist preliminary evidence before qualification");
   for Invalid in 1 .. 7 loop
      Wrong := Observed;
      case Invalid is
         when 1 => Wrong.Candidate_Id := Digest ("another-candidate");
         when 2 => Wrong.Request_Digest := Digest ("another-measurement");
         when 3 => Wrong.Assessment_Run := Wrong.Assessment_Run + 1;
         when 4 => Wrong.Native.Generation := Wrong.Native.Generation + 1;
         when 5 => Wrong.Qualification_Digest := Digest ("unretained-qualification");
         when 6 => Wrong.Preliminary_Report := Null_Unbounded_String;
         when others => Wrong.Preliminary_Report := To_Unbounded_String ("invalid-report");
      end case;
      P.Decide_Observed (Store, To_String (Work.Work_Id), Wrong, Baseline, Proposed, Global, Local,
                         Observed_Grants, Now + 1_000, Decision, Result);
      Assert (Result.Kind /= Success and then not Decision.Approved and then Length (Decision.Evidence_Digest) = 0,
              "observed protection accepted substituted or incomplete provenance");
   end loop;
   P.Decide_Observed (Store, To_String (Work.Work_Id), Observed, Baseline, Proposed, Global, Local,
                      Grants, Now + 1_000, Decision, Result);
   Assert (Result.Kind = Authorization_Required and then not Decision.Approved,
           "an old-subject approval cannot authorize the newly observed report");
   Check_Retained_Conclusion;
end Check_Observed_Preliminary;
