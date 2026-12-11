with Quality_Manager.Integrations.Quality.Operations;

separate (Quality_Manager.Releases)
procedure Qualify_With_Remediation
  (Item                : in out Context;
   Maintenance_Context : in out Quality_Manager.Maintenance.Context;
   Quality             : Quality_Manager.Integrations.Quality.Adapter;
   Release_Id          : String;
   Alire_Executable    : String;
   Git_Executable      : String;
   Maximum_Cycles      : Positive;
   Decision            : out Qualification_Decision;
   Result              : out Operation_Result;
   Qualification_Attempt : Natural := 0;
   Lease_Owner : String := "";
   Lease_Generation : Interfaces.Unsigned_64 := 0;
   Lease_Seconds : Positive := 3_900) is
   Candidate  : Quality_Manager.Storage.Schema.Release;
   Evidence   : Quality_Manager.Verification.Assessment_Evidence;
   Commit     : Unbounded_String;
   Selector   : Unbounded_String;
   Cycle      : Natural := 0;
   Attempt : Positive := 1;
   Previous_Fence : constant Integrations.Processes.Cancellation_Check := Integrations.Processes.Current_Fence;
   Guard_Result : Operation_Result;
   Guard_Stopped : Boolean := False;

   task Heartbeat is
      entry Start;
      entry Check (Outcome : out Operation_Result);
      entry Stop (Outcome : out Operation_Result);
   end Heartbeat;

   task body Heartbeat is
      use Ada.Real_Time;
      Status : Operation_Result;
      Period : constant Time_Span := To_Time_Span (Duration (Lease_Seconds) / 4);
      Next_Renewal : Time;
      Done : Boolean := False;

      function Now return Interfaces.Unsigned_64 is
        (Interfaces.Unsigned_64 (Long_Long_Integer'Max
          (0, Long_Long_Integer (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)))));

      procedure Validate is
         Value : Storage.Stored_Entity;
      begin
         if Status.Kind /= Success or else Lease_Owner = "" then return; end if;
         Storage.Read (Item.Database.all, "lease:active-coordinator", Value, Status);
         if Status.Kind = Success and then
           (Value.Kind /= Storage.Lease_Record or else To_String (Value.State) /= Lease_Owner
            or else Value.Generation /= Lease_Generation
            or else Interfaces.Unsigned_64'Value (To_String (Value.Payload)) <= Now)
         then
            Status := Make_Result (Authorization_Required, "release coordinator lease was lost", "qm.lease.lost");
         end if;
      exception
         when others =>
            Status := Make_Result (Integrity_Error, "release lease validation failed", "qm.release.lease");
      end Validate;

      procedure Renew is
         Current : constant Interfaces.Unsigned_64 := Now;
      begin
         if Status.Kind /= Success or else Lease_Owner = "" then return; end if;
         if Interfaces.Unsigned_64 (Lease_Seconds) > Interfaces.Unsigned_64'Last - Current then
            Status := Make_Result (Integrity_Error, "release lease expiration overflow", "qm.release.lease");
         else
            Storage.Renew_Exclusive_Lease
              (Item.Database.all, "active-coordinator", Lease_Owner, Lease_Generation,
               Current, Current + Interfaces.Unsigned_64 (Lease_Seconds), Status);
         end if;
      exception
         when others =>
            Status := Make_Result (Integrity_Error, "release lease renewal failed", "qm.release.lease");
      end Renew;
   begin
      accept Start;
      Validate;
      Next_Renewal := Clock + Period;
      while not Done loop
         select
            accept Check (Outcome : out Operation_Result) do
               Validate;
               Outcome := Status;
            end Check;
         or
            accept Stop (Outcome : out Operation_Result) do
               Validate;
               Outcome := Status;
               Done := True;
            end Stop;
         or
            delay until Next_Renewal;
            Renew;
            Next_Renewal := Clock + Period;
         end select;
      end loop;
   end Heartbeat;

   function Authorized return Boolean is
      Status : Operation_Result;
      use type Integrations.Processes.Cancellation_Check;
   begin
      Heartbeat.Check (Status);
      return Status.Kind = Success and then (Previous_Fence = null or else Previous_Fence.all);
   end Authorized;

   procedure Stop_Guard is
   begin
      if not Guard_Stopped then
         Integrations.Processes.Set_Fence (Previous_Fence);
         Heartbeat.Stop (Guard_Result);
         Guard_Stopped := True;
         if Guard_Result.Kind /= Success then
            Decision.Qualified := False;
            Result := Make_Result (Interrupted, Message (Guard_Result), "qm.release.lease-lost");
         end if;
      end if;
   end Stop_Guard;

   function Observation_Key return String is
     ("release-observation:" & Release_Id & ":" & N (Candidate.Generation) & ":" & N (Attempt));

   procedure Observe_New_Candidate is
      Arguments : Quality_Manager.Integrations.Processes.String_Vectors.Vector;
      Descriptor : Storage.Stored_Entity;
      Observation_Cycle : Positive;
      Observed_Commit : Unbounded_String;
      Saved_Request : Verification.Assessment_Request;
      Observed_Source : Unbounded_String;
   begin
      Selector := To_Unbounded_String
        (Ada.Strings.Fixed.Trim
           (Positive'Image (Candidate.Project.Quality_Project_Id), Ada.Strings.Both));
      Arguments.Append (To_Unbounded_String ("rev-parse"));
      Arguments.Append (To_Unbounded_String ("HEAD"));
      Execute_Simple
        (Git_Executable, Arguments, To_String (Candidate.Project.Canonical_Path), Commit, Result);
      if Result.Kind /= Success then return; end if;
      if Commit = Candidate.Candidate_Commit then
         Result := Make_Result
           (Authorization_Required, "release remediation has not produced a new committed candidate",
            "qm.release.remediation-pending");
         return;
      end if;
      Storage.Read (Item.Database.all, Observation_Key, Descriptor, Result);
      if Result.Kind = Not_Found then
         Descriptor :=
           (Internal_Id => 1, Kind => Storage.Release_Record, Entity_Key => To_Unbounded_String (Observation_Key),
            State => To_Unbounded_String ("OBSERVING"), Terminal => True, Generation => 1,
            Payload => To_Unbounded_String
              ("{""cycle"":" & N (Cycle) & ",""commit"":" & Q (To_String (Commit))
               & ",""candidate_digest"":" & Q (Candidate_Digest (Candidate)) & "}"));
         Storage.Put (Item.Database.all, Descriptor, Result);
      end if;
      if Result.Kind /= Success then return; end if;
      if Descriptor.Kind /= Storage.Release_Record or else not Descriptor.Terminal
        or else To_String (Descriptor.State) /= "OBSERVING"
        or else JSON_String (To_String (Descriptor.Payload), "commit") /= To_String (Commit)
        or else JSON_String (To_String (Descriptor.Payload), "candidate_digest") /= Candidate_Digest (Candidate)
        or else JSON_Natural (To_String (Descriptor.Payload), "cycle") = 0
      then
         Result := Make_Result (Integrity_Error, "candidate observation identity changed", "qm.release.observation");
         return;
      end if;
      Observation_Cycle := JSON_Natural (To_String (Descriptor.Payload), "cycle");
      declare
         package O renames Quality_Manager.Integrations.Quality.Operations;
         Operation : constant Identities.Operation_Id := Qualification_Operation
           (Release_Id, Candidate.Generation, "candidate-observation:" & N (Observation_Cycle), Attempt);
         Bound : O.Binding;
         Caller : constant String := "qm:observe:" & Identities.Canonical_Digest
           ([Identities.Text_Value (Storage.Identity (Item.Database.all)),
             Identities.Number_Value (Interfaces.Unsigned_64 (Operation))]);
         Logical_Attempt : constant String := "commit:" & To_String (Commit);
      begin
         Verification.Read_Assessment_Request (Item.Database.all, Operation, Saved_Request, Result);
         if Result.Kind = Success then
            Observed_Source := Saved_Request.Candidate_Source;
         elsif Result.Kind = Not_Found then
            O.Bind_Request (Quality, Candidate.Project.Quality_Project_Id, Caller, Logical_Attempt, "release",
                            Bound, Result);
            if Result.Kind /= Success then return; end if;
            Observed_Source := To_Unbounded_String (O.Source_Fingerprint (Bound));
            if not O.Matches (Bound, Candidate.Project, Caller, Logical_Attempt, To_String (Observed_Source),
                              To_String (Candidate.Policy_Digest), To_String (Candidate.Toolchain))
            then
               Result := Make_Result
                 (Stale_Evidence, "candidate observation bindings changed", "qm.release.observation-binding");
               return;
            end if;
         else return;
         end if;
      end;
      Verification.Establish_Assessment
        (Item.Database.all, Quality,
         (Operation => Qualification_Operation
            (Release_Id, Candidate.Generation, "candidate-observation:" & N (Observation_Cycle), Attempt),
          Work_Id => To_Unbounded_String ("release:" & Release_Id & ":candidate-observation:" & N (Observation_Cycle)),
          Project => Candidate.Project, Project_Selector => Selector, Profile => To_Unbounded_String ("release"),
          Candidate_Source => Observed_Source, Policy_Fingerprint => Candidate.Policy_Digest,
          Toolchain_Fingerprint => Candidate.Toolchain), Evidence, Result);
      if Result.Kind /= Success then
         return;
      elsif not Evidence.Completed or else not Evidence.Complete
        or else Evidence.Project_Id /= Candidate.Project.Quality_Project_Id
        or else Evidence.Project_Path /= Candidate.Project.Canonical_Path
      then
         Result := Make_Result
           (Stale_Evidence, "remediation did not produce complete candidate evidence",
            "qm.release.remediation-evidence");
         return;
      end if;
      Execute_Simple
        (Git_Executable, Arguments, To_String (Candidate.Project.Canonical_Path), Observed_Commit, Result);
      if Result.Kind /= Success then
         return;
      elsif Observed_Commit /= Commit then
         Result := Make_Result (Stale_Evidence, "candidate changed during observation", "qm.release.observation");
         return;
      elsif Commit = Candidate.Candidate_Commit
        or else Evidence.Source_Fingerprint = Candidate.Source_Digest
      then
         Result := Make_Result
           (Authorization_Required,
            "release remediation has not produced a new committed candidate",
            "qm.release.remediation-pending");
         return;
      end if;
      if not Integrations.Processes.Fence_Allows_Execution then
         Result := Make_Result (Interrupted, "release coordinator ownership lost", "qm.release.lease-lost");
         return;
      end if;
      New_Generation
        (Item, Release_Id, To_String (Commit), To_String (Evidence.Source_Fingerprint),
         To_String (Evidence.Policy_Fingerprint), To_String (Evidence.Toolchain_Fingerprint),
         To_String (Candidate.Release_Config), Result);
   end Observe_New_Candidate;
begin
   Decision := (others => <>);
   Heartbeat.Start;
   if Lease_Owner /= "" then Integrations.Processes.Set_Fence (Authorized'Unrestricted_Access); end if;
   Qualify_With_Tools
     (Item, Quality, Release_Id, Alire_Executable, Git_Executable, Decision, Result, Qualification_Attempt);
   while Result.Kind = Negative_Result and then Cycle < Maximum_Cycles loop
      Cycle := Cycle + 1;
      Load_Release (Item, Release_Id, Candidate, Result);
      exit when Result.Kind /= Success;
      Begin_Qualification_Attempt (Item, Release_Id, "", Attempt, Result);
      exit when Result.Kind /= Success;
      Selector := To_Unbounded_String
        (Ada.Strings.Fixed.Trim
           (Positive'Image (Candidate.Project.Quality_Project_Id), Ada.Strings.Both));
      declare
         Descriptor : Storage.Stored_Entity;
      begin
         Storage.Read (Item.Database.all, Observation_Key, Descriptor, Result);
         if Result.Kind = Not_Found then
            Quality_Manager.Maintenance.Run_Cycle
              (Maintenance_Context, To_String (Selector), False, Result);
         end if;
      end;
      exit when Result.Kind /= Success;
      Observe_New_Candidate;
      exit when Result.Kind /= Success;
      Qualify_With_Tools
        (Item, Quality, Release_Id, Alire_Executable, Git_Executable, Decision, Result);
   end loop;
   if Result.Kind = Negative_Result and then Cycle = Maximum_Cycles then
      Result := Make_Result
        (Negative_Result, "release remediation budget exhausted", "qm.release.remediation-budget");
   end if;
   Stop_Guard;
exception
   when others =>
      Stop_Guard;
      raise;
end Qualify_With_Remediation;
