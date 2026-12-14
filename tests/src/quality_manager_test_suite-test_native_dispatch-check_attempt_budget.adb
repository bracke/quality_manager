separate (Quality_Manager_Test_Suite.Test_Native_Dispatch)
procedure Check_Attempt_Budget is
   package S renames Quality_Manager.Storage;
   Work : S.Schema.Work_Item := Boundary_Work ("budget-exhausted", Quality_Manager.Model.Queued, "candidate-source");
   Published : constant S.Schema.Dispatch := Boundary_Mapping ("budget-exhausted", "work:budget-exhausted");
   Count : Positive;
   Operation, Original_Operation : Quality_Manager.Identities.Operation_Id;
   Attempt : S.Schema.Attempt;
   Ended : S.Schema.Work_Item;
begin
   Work.Project.Canonical_Path := To_Unbounded_String ("/budget-exhausted");
   S.Records.Save (Store, Work, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "bounded retry work is retained");
   S.Records.Save (Store, Published, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "bounded retry dispatch is retained");
   for Number in 1 .. 2 loop
      Quality_Manager.Dispatch.Next_Execution_Attempt
        (Store, To_String (Published.Dispatch_Id), Count, Operation, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Count = Number,
              "retained failed attempts keep their counted sequence");
      Attempt :=
        (Attempt => Quality_Manager.Identities.Attempt_Id (Operation), Attempt_Number => Number,
         Dispatch_Id => Published.Dispatch_Id,
         Execution_Identity => To_Unbounded_String (Quality_Manager.Dispatch.Operation_Name (Operation)),
         Started_At => 1, Finished_At => 2, Timeout_Seconds => 60, Outcome => Quality_Manager.Model.Execution_Failed);
      S.Records.Save (Store, Attempt, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "failed counted attempt is persisted");
   end loop;
   Original_Operation := Operation;
   declare
      Epoch : Interfaces.Unsigned_64 := 0;
      Resource : constant String := "project-execution:" & Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Work.Project.Quality_Database_Id)),
          Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Work.Project.Quality_Project_Id)),
          Quality_Manager.Identities.Text_Value (To_String (Work.Project.Canonical_Path))]);
   begin
      S.Acquire_Exclusive_Lease (Store, Resource, "budget-owner", Future - 3_600, Future, Epoch, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "budget decision has a live project owner");
      Quality_Manager.Dispatch.Execute_Persisted
        (Store, Runner, To_String (Work.Work_Id), "other-owner", 10, Future, 60, Snapshot, Result,
         Maximum_Attempts => 2);
      Assert (Result.Kind = Quality_Manager.Results.Not_Ready,
              "budget exhaustion cannot bypass another coordinator's live lease");
   end;
   Quality_Manager.Dispatch.Execute_Persisted
     (Store, Runner, To_String (Work.Work_Id), "budget-owner", 10, Future, 60, Snapshot, Result,
      Maximum_Attempts => 2);
   Assert (Result.Kind = Quality_Manager.Results.Negative_Result,
           "an exhausted dispatch ran an extra native attempt after being queued again: "
           & Result.Kind'Image & " " & Quality_Manager.Results.Message (Result));
   S.Decoding.Read_Work (Store, To_String (Work.Work_Id), Ended, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success
           and then Ended.State = Quality_Manager.Model.Needs_Intervention,
           "exhausted attempts need a durable intervention state");
   Quality_Manager.Dispatch.Latest_Execution_Attempt
     (Store, To_String (Published.Dispatch_Id), Count, Operation, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success and then Count = 2 and then Operation = Original_Operation,
           "refusing an exhausted dispatch changed its attempt count or identity");
end Check_Attempt_Budget;
