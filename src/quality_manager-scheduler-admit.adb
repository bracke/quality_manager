with Quality_Manager.Resources.Estimates;

separate (Quality_Manager.Scheduler)
procedure Admit
     (Item : in out Scheduler_Type; Owner : String; Expires : Interfaces.Unsigned_64;
      Resolve : not null access procedure
        (Work, Project : String; Kind : Work_Resource; Request : out Storage.Capacity_Request;
         Status : out Results.Operation_Result);
      Held : out Admission; Result : out Results.Operation_Result) is
   use Results;
   use Quality_Manager.Resources.Estimates;
   Skip : Work_Ids.Set;
   Value : Queue_Entry;
   Request : Storage.Capacity_Request;
   Found : Boolean;
   Selected : Admission;
   procedure Restore is
   begin
      Queue_State.Release (Item.Scheduler_Id, To_String (Value.Candidate.Work_Id), Retry => True);
   end Restore;
begin
   Held := (others => <>);
   if not Item.Bounded or else Item.Database = null or else Item.Scheduler_Id = 0 then
      Result := Make_Result (Invalid_Request, "bounded queue and coordinator required");
      return;
   end if;
   Result := Make_Result (Not_Ready, "no available worker slot or eligible work");
   for Attempt in 1 .. Natural'Min (Pending_Count (Item), 256) loop
      Queue_State.Take
        (Item.Scheduler_Id, Item.Assessment_Workers, Item.Agent_Workers, Skip, Value, Found);
      exit when not Found;
      begin
         Resolve (To_String (Value.Candidate.Work_Id), To_String (Value.Project_Resource),
                  Value.Resource, Request, Result);
      exception
         when others =>
            Restore;
            Result := Make_Result (Execution_Error, "resource demand resolver failed");
            return;
      end;
      if Is_Stopping (Item) then
         Restore;
         Result := Make_Result (Interrupted, "scheduler stopped during capacity resolution");
         return;
      end if;
      if Result.Kind = Success then
         if (case Value.Resource is
                when Assessment_Resource => Request.Work not in Assessment | Proof,
                when Agent_Resource => Request.Work /= Agent,
                when Integration_Resource => Request.Work /= Proof)
         then
            Restore;
            Result := Make_Result (Integrity_Error, "work and capacity class differ");
            return;
         end if;
         Selected := (Scheduler_Id => Item.Scheduler_Id, Coordinator => To_Unbounded_String
                        (Storage.Identity (Item.Database.all)), Work => Value.Candidate.Work_Id,
                      Job => To_Unbounded_String (Job_Key (To_String (Value.Candidate.Work_Id),
                                                            To_String (Value.Project_Resource), Value.Resource)),
                      Kind => Value.Resource, Owner => To_Unbounded_String (Owner), Expires => Expires, Fence => 0);
         Storage.Capacity_Lease
           (Item.Database.all, Storage.Reserve_Capacity, To_String (Selected.Job), Owner,
            Expires, Selected.Fence, Result, Request, Fresh_Only => True);
         if Result.Kind = Success then
            if Queue_State.Blocked (Item.Scheduler_Id) then
               Held := Selected;
               Result := Make_Result (Interrupted, "health changed during reservation, reconcile before release");
               return;
            elsif Is_Stopping (Item) then
               Storage.Capacity_Lease
                 (Item.Database.all, Storage.Release_Capacity, To_String (Selected.Job), Owner,
                  Expires, Selected.Fence, Result);
               if Result.Kind = Success then
                  Restore;
                  Result := Make_Result (Interrupted, "scheduler stopped during reservation");
               else
                  Held := Selected;
               end if;
               return;
            end if;
            Held := Selected;
            return;
         end if;
      end if;
      Restore;
      exit when Result.Kind not in Not_Ready | Temporarily_Unavailable | Resource_Limit | Stale_Evidence;
      Skip.Include (To_String (Value.Candidate.Work_Id));
   end loop;
end Admit;
