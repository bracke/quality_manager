separate (Quality_Manager.Storage)
procedure With_Assessment_Reservation
  (Item : in out Store; Project : Quality_Manager.Identities.Project_Key;
      Work_Id : String; Operation : Quality_Manager.Identities.Operation_Id;
      Lease : in out Assessment_Lease; Work : not null access procedure;
      Result : out Operation_Result) is
   subtype Seconds is Interfaces.Unsigned_64;
   function Now return Seconds is
     (Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));
   Owner : constant String := To_String (Lease.Owner);
   Subject : constant String := Project_Record_Key (Project);
   Digest : constant String := Subject (Subject'Last - 63 .. Subject'Last);
   Execution : constant String := "project-execution:" & Digest;
   Integration : constant String := "project-integration:" & Digest;
   Deadline : constant Seconds := Now + Seconds (Lease.Seconds);
   Exec_Fence, Integration_Fence : Seconds := 0;
   Original : array (1 .. 3) of Stored_Entity;

   procedure Drop (Resource : String; Fence : in out Seconds) is
      Local : Operation_Result;
   begin
      if Fence = 0 or else not Is_Open (Item) then return; end if;
      Release_Lease (Item, Resource, Owner, Fence, Local);
      if Local.Kind /= Success then Result := Local; end if;
      Fence := 0;
   end Drop;

   procedure Capture (Index : Positive; Key : String; Kind : Record_Kind) is
   begin
      if Result.Kind /= Success then return; end if;
      Read (Item, Key, Original (Index), Result);
      if Result.Kind = Success and then (Original (Index).Kind /= Kind or else Original (Index).Terminal) then
         Result := Make_Result (Integrity_Error, "invalid assessment reservation subject");
      end if;
   end Capture;

   procedure Invoke is
      Current : Stored_Entity;
      Subject_Work : Quality_Manager.Storage.Schema.Work_Item;
      use type Quality_Manager.Identities.Operation_Id;
      Reopened : Operation_Result;
   begin
      if Lease.Generation = 0 then
         Result := Make_Result (Authorization_Required, "missing coordinator fence");
         return;
      end if;
      Renew_Exclusive_Lease (Item, "active-coordinator", Owner, Lease.Generation, Now, Deadline, Result);
      Capture (1, Subject, Project_Record);
      Capture (2, Work_Id, Work_Item_Record);
      Capture (3, Operation_Key (Operation), Journal_Record);
      if Result.Kind /= Success then return; end if;
      Decoding.Decode_Work (Original (2), Subject_Work, Result);
      if Result.Kind /= Success then return; end if;
      if not Quality_Manager.Identities.Equal (Subject_Work.Project, Project)
        or else Subject_Work.Finding_Identities /= "__assessment__"
        or else Subject_Work.State /= Quality_Manager.Model.Executing
        or else Operation /= Quality_Manager.Identities.Operation_Identity ("maintenance-assessment", Work_Id)
        or else Original (3).State /= "INVOKING"
      then
         Result := Make_Result (Integrity_Error, "assessment request is not the active project operation");
         return;
      end if;
      Acquire_Exclusive_Lease (Item, Execution, Owner, Now, Deadline, Exec_Fence, Result);
      if Result.Kind /= Success then return; end if;
      Acquire_Exclusive_Lease (Item, Integration, Owner, Now, Deadline, Integration_Fence, Result);
      if Result.Kind /= Success then return; end if;
      Release_Lease (Item, "active-coordinator", Owner, Lease.Generation, Result);
      if Result.Kind /= Success then return; end if;
      Lease.Generation := 0;

      --  No coordinator transaction or handle is held during the producer call.
      begin
         With_Independent_Writer (Item, Work, Reopened);
      exception
         when others =>  --  AQ: audited exception boundary
            Reopened := Make_Result (Interrupted, "producer invocation interrupted");
      end;
      if not Is_Open (Item) then
         Result := Make_Result (Interrupted, "assessment coordinator unavailable after invocation");
         return;
      end if;
      Acquire_Exclusive_Lease
        (Item, "active-coordinator", Owner, Now, Now + Seconds (Lease.Seconds), Lease.Generation, Result);
      if Result.Kind /= Success then return; end if;
      if Reopened.Kind /= Success then Result := Reopened; return; end if;

      --  Never replace an expired or superseded project fence during adoption.
      Renew_Exclusive_Lease (Item, Execution, Owner, Exec_Fence, Now, Deadline, Result);
      if Result.Kind /= Success then return; end if;
      Renew_Exclusive_Lease (Item, Integration, Owner, Integration_Fence, Now, Deadline, Result);
      if Result.Kind /= Success then return; end if;
      for Prior of Original loop
         Read (Item, To_String (Prior.Entity_Key), Current, Result);
         if Result.Kind /= Success then return; end if;
         if Current /= Prior then
            Result := Make_Result (Stale_Evidence, "assessment state changed during producer invocation");
            return;
         end if;
      end loop;
   end Invoke;
begin
   Invoke;
   Drop (Integration, Integration_Fence);
   Drop (Execution, Exec_Fence);
exception
   when others =>  --  AQ: audited exception boundary
      Result := Make_Result (Interrupted, "assessment reservation interrupted");
      Drop (Integration, Integration_Fence);
      Drop (Execution, Exec_Fence);
end With_Assessment_Reservation;
