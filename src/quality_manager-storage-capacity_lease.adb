separate (Quality_Manager.Storage)
procedure Capacity_Lease
     (Item : in out Store; Action : Capacity_Action; Job, Owner : String;
      Expires : Resources.Amount; Fence : in out Resources.Amount;
      Result : out Results.Operation_Result; Request : Capacity_Request := (others => <>);
      Fresh_Only : Boolean := False) is
   package C renames Resources.Estimates;
   subtype Amount is Resources.Amount;
   use type C.Budget;
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Status : Database.Status.Result;
   Cursor : Entity_Tables.Cursor;
   Filter : constant Database.Predicates.Predicate :=
     Database.Predicates.Column_Equals (1, Database.Values.From_Text (Encode (Image (Lease_Record))));
   Key : constant String := "capacity:" & Job;
   Existing : Stored_Entity;
   Finished : Boolean := False;
   Next : Positive := Item.Next_Id;
   procedure Log_Decision (Decision : Operation_Result; Generation : Amount) is
      Key : constant String := "capacity:decision:" & Job & ":" & Number_Image (Next);
      Event : Stored_Entity :=
        (Next, Event_Record, To_Unbounded_String (Key), Null_Unbounded_String,
         Null_Unbounded_String, True, 1);
   begin
      Frames.Put (Event.Payload, Decision.Kind'Image);
      Frames.Put (Event.Payload, (if Decision.Kind = Success then "capacity reserved" else Message (Decision)));
      Frames.Put (Event.Payload, Lease_Time'Image);
      Frames.Put (Event.Payload, Generation'Image);
      Event.State := To_Unbounded_String (Capacity_Seal (Item, Event));
      Next := Next + 1;
      Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Event);
   end Log_Decision;

   Found : Boolean := False;
   Now : Amount;
   Free, Cost, Required : C.Budget;
   Outstanding : Natural := 0;
   Overcommitted : Boolean := False;
   Details : Unbounded_String;
   function Decimal (Value : Amount) return String is
      Raw : constant String := Value'Image;
   begin
      return Raw (2 .. Raw'Last);
   end Decimal;
   function Amounts (Value : C.Budget) return String is
     (" memory_bytes=" & Decimal (Value.Memory) & " disk_bytes=" & Decimal (Value.Disk)
      & " cpu_cores=" & Decimal (Value.CPU));
   Invalid, Shortage : exception;

   function Digest (S : String) return Boolean is
     (S'Length = 64 and then (for all X of S => X in '0' .. '9' | 'a' .. 'f'));

   Plan : Unbounded_String;

   function Plan_Id return String is
      Data : Unbounded_String;
   begin
      Frames.Put (Data, To_String (Request.Policy.Deployment_Identity));
      Frames.Put (Data, To_String (Request.Root));
      Frames.Put (Data, To_String (Request.Model_Id));
      Frames.Put (Data, Request.Work'Image);
      return GNAT.SHA256.Digest (To_String (Data));
   end Plan_Id;

   function Payload (Demand : C.Budget; Binding : String) return Unbounded_String is
      Data : Unbounded_String;
   begin
      Frames.Put (Data, Owner);
      Frames.Put (Data, Expires'Image);
      Frames.Put (Data, Demand.Memory'Image);
      Frames.Put (Data, Demand.Disk'Image);
      Frames.Put (Data, Demand.CPU'Image);
      Frames.Put (Data, Binding);
      return Data;
   end Payload;

   procedure Inspect (Row : Stored_Entity) is
      Name : constant String := To_String (Row.Entity_Key);
      Bytes : constant String := To_String (Row.Payload);
      Pos : Positive := 1;
      function Number return Amount is
         Raw : constant String := Frames.Take (Bytes, Pos);
         N : constant Amount := Amount'Value (Raw);
      begin
         if N'Image /= Raw then raise Invalid; end if;
         return N;
      end Number;
      Demand : C.Budget;
      Until_Time : Amount;
      Binding : Unbounded_String;
   begin
      if Ada.Strings.Fixed.Index (Name, "capacity:") /= 1 then return; end if;
      if not Digest (Name (10 .. Name'Last)) or else Row.Generation = 0 or else Row.State /= Capacity_Seal (Item, Row)
        or else not Digest (Frames.Take (Bytes, Pos))
      then raise Invalid; end if;
      Until_Time := Number;
      if Until_Time = 0 then raise Invalid; end if;
      Demand.Memory := Number;
      Demand.Disk := Number;
      Demand.CPU := Number;
      Binding := To_Unbounded_String (Frames.Take (Bytes, Pos));
      if not Digest (To_String (Binding)) or else Pos /= Bytes'Last + 1
        or else Demand.Memory = 0 or else Demand.CPU = 0 then raise Invalid; end if;
      if Name = Key then
         if Found then raise Invalid; end if;
         Found := True;
         Existing := Row;
         Cost := Demand;
         Plan := Binding;
      elsif Action = Reserve_Capacity and then not Row.Terminal then
         --  Even an expired worker can still be consuming resources.
         Outstanding := Outstanding + 1;
         if Outstanding <= 4 then
            Append (Details, " held_by=" & Name (10 .. Name'Last) & " expires_unix=" & Decimal (Until_Time)
                    & " expired=" & Boolean'Image (Until_Time <= Now) & Amounts (Demand));
         end if;
         --  Keep scanning to report the actual remaining budget, including
         --  reservations that individually exceed today's sample.
         if Demand.Memory > Free.Memory or else Demand.Disk > Free.Disk or else Demand.CPU > Free.CPU then
            Overcommitted := True;
         end if;
         Free := (Free.Memory - Amount'Min (Free.Memory, Demand.Memory),
                  Free.Disk - Amount'Min (Free.Disk, Demand.Disk),
                  Free.CPU - Amount'Min (Free.CPU, Demand.CPU));
      end if;
   end Inspect;

   procedure Decide is
      View : C.Estimate;
      Row : Stored_Entity;
   begin
      Now := Lease_Time;
      if Action = Reserve_Capacity then
         View := C.Evaluate (Request.Policy, Request.Observation, To_String (Request.Root),
                             To_String (Request.Model_Id), Now, Request.Work, Request.Scratch, Request.Workers);
         Result := View.Result;
         if Result.Kind /= Success then return; end if;
         Free := View.Available;
         Required := View.Required;
      end if;
      Status := Entity_Tables.Scan (Tx, Item.DB, Item.Table, Filter, Cursor);
      while Database.Status.Is_Ok (Status) and then Entity_Tables.Has_Element (Cursor) loop
         Inspect (Entity_Tables.Element (Cursor));
         Status := Entity_Tables.Next (Tx, Item.DB, Item.Table, Filter, Cursor);
      end loop;
      if not Database.Status.Is_Ok (Status) then
         Result := Database_Failure (Status, "scan resource leases");
         return;
      end if;
      Result := Make_Result (Stale_Evidence, "resource lease expired, released or fenced");
      if Action /= Release_Capacity and then Expires <= Lease_Time then return; end if;
      if Action = Reserve_Capacity then
         if Lease_Time /= Now and then
           C.Evaluate (Request.Policy, Request.Observation, To_String (Request.Root), To_String (Request.Model_Id),
                       Lease_Time, Request.Work, Request.Scratch, Request.Workers).Result.Kind /= Success
         then return; end if;
         if Overcommitted or else View.Required.Memory > Free.Memory or else View.Required.Disk > Free.Disk
           or else View.Required.CPU > Free.CPU then raise Shortage; end if;
         if Found and then not Existing.Terminal then
            if Fresh_Only or else Existing.Payload /= Payload (View.Required, Plan_Id)
              or else Cost /= View.Required then return; end if;
            Fence := Existing.Generation;
            Result := Make_Result (Success);
            return;
         end if;
         if Found and then Existing.Payload = Payload (Cost, To_String (Plan)) then return; end if;
         if Found and then Existing.Generation >= Amount (Interfaces.Integer_64'Last) then raise Invalid; end if;
         Row := (Internal_Id => (if Found then Existing.Internal_Id else Item.Next_Id),
                 Kind => Lease_Record, Entity_Key => To_Unbounded_String (Key),
                 State => <>, Payload => Payload (View.Required, Plan_Id), Terminal => False,
                 Generation => (if Found then Existing.Generation + 1 else 1));
      else
         if not Found or else Existing.Generation /= Fence
           or else Existing.Payload /= Payload (Cost, To_String (Plan))
         then return; end if;
         if Action = Check_Capacity or else Existing.Terminal then
            if not Existing.Terminal or else Action = Release_Capacity then Result := Make_Result (Success); end if;
            return;
         end if;
         Row := Existing;
         Row.Terminal := True;
      end if;
      Row.State := To_Unbounded_String (Capacity_Seal (Item, Row));
      if Found then
         Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Row);
      else
         if Item.Next_Id = Positive'Last then raise Invalid; end if;
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Row);
      end if;
      if not Database.Status.Is_Ok (Status) then
         Result := Database_Failure (Status, "persist resource lease");
         return;
      end if;
      if not Found then Next := Next + 1; end if;
      if Action = Reserve_Capacity and then Fresh_Only then
         Log_Decision (Make_Result (Success), Row.Generation);
         if not Database.Status.Is_Ok (Status) then
            Result := Database_Failure (Status, "save capacity decision");
            return;
         end if;
      end if;
      Status := Database.Transactions.Commit (Tx);
      Finished := True;
      if not Database.Status.Is_Ok (Status) then
         Result := Database_Failure (Status, "commit resource lease");
         return;
      end if;
      Item.Next_Id := Next;
      Fence := Row.Generation;
      Result := Make_Result (Success);
   end Decide;
begin
   if not Digest (Job) or else not Digest (Owner) or else Expires = 0
     or else (Action = Reserve_Capacity) /= (Fence = 0)
   then
      Result := Make_Result (Invalid_Request, "invalid capacity lease binding");
      return;
   end if;
   if Action = Check_Capacity then Begin_Read (Item, Tx, Result); else Begin_Write (Item, Tx, Result); end if;
   if Result.Kind /= Success then return; end if;
   begin
      Decide;
   exception
      when Shortage =>
         Result := Make_Result
           (Resource_Limit, "defer for outstanding reservations job=" & Job & " requested" & Amounts (Required)
            & " remaining" & Amounts (Free) & " reservations_seen=" & Outstanding'Image
            & To_String (Details) & " next=confirm-worker-stop-before-release", "qm.capacity.reserved");
   end;
   if not Finished and then Fresh_Only and then Action = Reserve_Capacity
     and then Result.Kind in Not_Ready | Resource_Limit | Stale_Evidence
   then
      Log_Decision (Result, 0);
      if Database.Status.Is_Ok (Status) then
         Status := Database.Transactions.Commit (Tx);
         Finished := True;
         if Database.Status.Is_Ok (Status) then Item.Next_Id := Next; end if;
      end if;
      if not Database.Status.Is_Ok (Status) then
         Result := Database_Failure (Status, "save capacity deferral");
      end if;
   end if;
   if not Finished then Database.Transactions.Rollback (Tx); end if;
exception
   when Invalid | Constraint_Error | Frames.Invalid | Ada.IO_Exceptions.Data_Error =>
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Integrity_Error, "corrupt or unsupported capacity lease");
end Capacity_Lease;
