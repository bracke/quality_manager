separate (Quality_Manager.Scheduler)
procedure Recover_Admission
     (Item : in out Scheduler_Type; Work, Project : String; Kind : Work_Resource;
      Owner : String; Expires, Fence : Interfaces.Unsigned_64;
      Confirm : not null access function
        (Coordinator, Job, Worker : String; Deadline, Generation : Interfaces.Unsigned_64) return Boolean;
      Result : out Results.Operation_Result) is
   use Results;
   use type Interfaces.Unsigned_64;
   Row : Storage.Stored_Entity;
   Job : constant String := Job_Key (Work, Project, Kind);
   Token : Interfaces.Unsigned_64 := Fence;
   Coordinator : Unbounded_String;
begin
   if not Item.Bounded or else Item.Database = null or else not Is_Stopping (Item)
     or else Queue_State.Blocked (Item.Scheduler_Id)
     or else Work = "" or else Project = "" or else Fence = 0 or else Expires = 0 or else Owner'Length /= 64
   then
      Result := Make_Result (Invalid_Request, "recovery requires a stopped bounded queue and exact lease");
      return;
   end if;
   Coordinator := To_Unbounded_String (Storage.Identity (Item.Database.all));
   begin
      if not Confirm (To_String (Coordinator), Job, Owner, Expires, Fence) then
         Result := Make_Result (Not_Ready, "worker quiescence is unconfirmed");
         return;
      end if;
   exception
      when others =>
         Result := Make_Result (Interrupted, "worker reconciliation unavailable");
         return;
   end;
   Storage.Read (Item.Database.all, Work, Row, Result);
   if Result.Kind /= Success then return; end if;
   if Row.Kind /= Storage.Work_Item_Record or else Project_Resource (To_String (Row.Payload)) /= Project
     or else To_String (Row.State) not in "QUEUED" | "CANCELLED"
     or else Row.Terminal /= (Row.State = "CANCELLED")
     or else Coordinator /= Storage.Identity (Item.Database.all) or else not Is_Stopping (Item)
     or else Queue_State.Blocked (Item.Scheduler_Id)
   then
      Result := Make_Result (Stale_Evidence, "work state or coordinator changed during recovery");
      return;
   end if;
   Storage.Capacity_Lease
     (Item.Database.all, Storage.Release_Capacity, Job, Owner, Expires, Token, Result);
   if Result.Kind /= Success then return; end if;
   Queue_State.Release (Item.Scheduler_Id, Work);
   Queue_State.Remove_Pending (Item.Scheduler_Id, Work);
   if Row.State = "QUEUED" then
      Enqueue (Item, Work);
      Result := Last_Result (Item);
   end if;
end Recover_Admission;
