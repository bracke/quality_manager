with Jsonlib.Serializers;

separate (Quality_Manager.Storage)
procedure Explain_Capacity
     (Item : in out Store; Job : String; Reply : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Results.Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   subtype Amount is Resources.Amount;
   Tx : Database.Transactions.Transaction;
   Status : Database.Status.Result;
   Cursor : Entity_Tables.Cursor;
   Filter : constant Database.Predicates.Predicate :=
     Database.Predicates.Column_Equals (1, Database.Values.From_Text (Encode (Image (Event_Record))));
   Prefix : constant String := "capacity:decision:" & Job & ":";
   Decision, Lease : Stored_Entity;
   Latest : Natural := 0;
   Data : Unbounded_String;
   Invalid : exception;
   function Quote (Value : String) return String is ('"' & Jsonlib.Serializers.Escape (Value) & '"');
   function Digest (S : String) return Boolean is
     (S'Length = 64 and then (for all X of S => X in '0' .. '9' | 'a' .. 'f'));

   function Number (Bytes : String; Pos : in out Positive) return Amount is
      Raw : constant String := Frames.Take (Bytes, Pos);
      N : constant Amount := Amount'Value (Raw);
   begin
      if Raw /= N'Image then raise Invalid; end if;
      return N;
   end Number;

   procedure Describe is
      Bytes : constant String := To_String (Decision.Payload);
      Pos : Positive := 1;
      Code : constant String := Frames.Take (Bytes, Pos);
      Reason : constant String := Frames.Take (Bytes, Pos);
      Observed : constant Amount := Number (Bytes, Pos);
      Token : constant Amount := Number (Bytes, Pos);
   begin
      if Code not in "SUCCESS" | "NOT_READY" | "RESOURCE_LIMIT" | "STALE_EVIDENCE" or else Reason = ""
        or else Pos /= Bytes'Last + 1 or else Observed = 0 or else (Code = "SUCCESS") /= (Token > 0)
      then raise Invalid; end if;
      Data := To_Unbounded_String
        ("{""schema_version"":1,""command"":""resources show"",""job"":" & Quote (Job)
         & ",""decision"":" & Quote (Code) & ",""reason"":" & Quote (Reason)
         & ",""decided_at"":" & Observed'Image & ",""decision_fence"":" & Token'Image);
      Find_In_Transaction (Item, Tx, "capacity:" & Job, Lease, Status);
      if Status.Code = Database.Status.Not_Found and then Token = 0 then
         Append (Data, ",""reservation"":null}");
         return;
      elsif not Database.Status.Is_Ok (Status) or else Lease.Kind /= Lease_Record
        or else Lease.State /= Capacity_Seal (Item, Lease) or else Lease.Generation = 0
        or else (Token > 0 and then Token /= Lease.Generation)
      then raise Invalid; end if;
      declare
         Raw : constant String := To_String (Lease.Payload);
         I : Positive := 1;
         Worker : constant String := Frames.Take (Raw, I);
         Deadline : constant Amount := Number (Raw, I);
         Memory : constant Amount := Number (Raw, I);
         Disk : constant Amount := Number (Raw, I);
         CPU : constant Amount := Number (Raw, I);
         Plan : constant String := Frames.Take (Raw, I);
      begin
         if I /= Raw'Last + 1 or else not Digest (Worker) or else not Digest (Plan)
           or else Deadline = 0 or else Memory = 0 or else CPU = 0 then raise Invalid; end if;
         Append (Data, ",""reservation"":{""status"":" &
                   Quote (if Lease.Terminal then "released"
                          elsif Deadline <= Lease_Time then "expired-held" else "active")
                 & ",""owner"":" & Quote (Worker) & ",""fence"":" & Lease.Generation'Image
                 & ",""expires"":" & Deadline'Image & ",""memory_bytes"":" & Memory'Image
                 & ",""disk_bytes"":" & Disk'Image & ",""workers"":" & CPU'Image & "}}");
      end;
   end Describe;
begin
   Reply := Null_Unbounded_String;
   if not Digest (Job) then Result := Make_Result (Invalid_Request, "invalid capacity job"); return; end if;
   Begin_Read (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Status := Entity_Tables.Scan (Tx, Item.DB, Item.Table, Filter, Cursor);
   while Database.Status.Is_Ok (Status) and then Entity_Tables.Has_Element (Cursor) loop
      declare
         Row : constant Stored_Entity := Entity_Tables.Element (Cursor);
      begin
         if Index (Row.Entity_Key, Prefix) = 1 then
            if Row.Entity_Key /= Prefix & Number_Image (Row.Internal_Id) or else Row.Generation /= 1
              or else not Row.Terminal or else Row.State /= Capacity_Seal (Item, Row) then raise Invalid; end if;
            if Row.Internal_Id > Latest then
               Latest := Row.Internal_Id;
               Decision := Row;
            end if;
         end if;
      end;
      Status := Entity_Tables.Next (Tx, Item.DB, Item.Table, Filter, Cursor);
   end loop;
   if not Database.Status.Is_Ok (Status) then
      Result := Database_Failure (Status, "inspect capacity decisions");
   elsif Latest = 0 then
      Result := Make_Result (Not_Found, "no capacity decision for that job");
   else
      Describe;
      Reply := Data;
      Result := Make_Result (Success);
   end if;
   Database.Transactions.Rollback (Tx);
exception
   when Invalid | Constraint_Error | Frames.Invalid | Ada.IO_Exceptions.Data_Error =>
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Integrity_Error, "invalid capacity decision or reservation");
end Explain_Capacity;
