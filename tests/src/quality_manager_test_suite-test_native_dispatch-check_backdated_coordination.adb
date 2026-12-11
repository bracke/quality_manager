separate (Quality_Manager_Test_Suite.Test_Native_Dispatch)
procedure Check_Backdated_Coordination is
   procedure Check_Future_Clock (Integrating : Boolean) is
      Name : constant String := (if Integrating then "future-integration" else "future-execution");
      Resource : constant String :=
        (if Integrating then "project-integration:" else "project-execution:") &
        Quality_Manager.Identities.Canonical_Digest
          ([Quality_Manager.Identities.Text_Value (To_String (Project.Quality_Database_Id)),
            Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Project.Quality_Project_Id)),
            Quality_Manager.Identities.Text_Value (To_String (Project.Canonical_Path))]);
   begin
      Persist_Boundary
        (Name, (if Integrating then Quality_Manager.Model.Awaiting_Integration else Quality_Manager.Model.Queued),
         "candidate-source");
      Quality_Manager.Storage.Put
        (Store, (Kind => Quality_Manager.Storage.Lease_Record,
                 Entity_Key => To_Unbounded_String ("lease:" & Resource),
                 State => To_Unbounded_String ("actual-owner"),
                 Payload => To_Unbounded_String (Interfaces.Unsigned_64'Image (Future)),
                 Generation => 1, others => <>), Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "live producer-clock lease is retained");
      if Integrating then
         Quality_Manager.Dispatch.Integrate_Persisted
           (Store, Runner, "work:" & Name, "other-owner", Future + 1, Future + 100, Snapshot, Result);
      else
         Quality_Manager.Dispatch.Execute_Persisted
           (Store, Runner, "work:" & Name, "other-owner", Future + 1, Future + 100, 60, Snapshot, Result);
      end if;
      Assert (Result.Kind = Quality_Manager.Results.Not_Ready,
              "future caller clock cannot expire another producer's live project lease");
      Quality_Manager.Storage.Release_Lease (Store, Resource, "actual-owner", 1, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "original lease ownership remains intact");
   end Check_Future_Clock;
begin
   Persist_Boundary ("backdated-execution", Quality_Manager.Model.Queued, "candidate-source");
   Quality_Manager.Dispatch.Execute_Persisted
     (Store, Runner, "work:backdated-execution", "owner", 1, 2, 60, Snapshot, Result);
   Assert (Result.Kind = Quality_Manager.Results.Invalid_Request,
           "backdated execution lease is refused before invoking native work");
   Quality_Manager.Storage.Read (Store, "work:backdated-execution", Loaded, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success
           and then To_String (Loaded.State) = Quality_Manager.Model.Queued'Image,
           "expired execution request leaves queued work unchanged");
   Persist_Boundary ("backdated-integration", Quality_Manager.Model.Awaiting_Integration, "candidate-source");
   Quality_Manager.Dispatch.Integrate_Persisted
     (Store, Runner, "work:backdated-integration", "owner", 1, 2, Snapshot, Result);
   Assert (Result.Kind = Quality_Manager.Results.Invalid_Request,
           "backdated integration lease is refused before invoking native work");
   Quality_Manager.Storage.Read (Store, "work:backdated-integration", Loaded, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success
           and then To_String (Loaded.State) = Quality_Manager.Model.Awaiting_Integration'Image,
           "expired integration request leaves work unchanged");
   Check_Future_Clock (False);
   Check_Future_Clock (True);
end Check_Backdated_Coordination;
