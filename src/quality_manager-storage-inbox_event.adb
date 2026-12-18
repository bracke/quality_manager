separate (Quality_Manager.Storage)
procedure Inbox_Event
     (Item : in out Store; Id : String; Save : Boolean; Data : in out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result; Stage : Boolean := False) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Status : Database.Status.Result;
   Row : Stored_Entity;
   Next : Positive := Item.Next_Id;
   Prefix : constant String := (if Stage then "production-stage" else "inbox");
   Marker : constant String := (if Stage then "PRODUCTION_STAGE_V1" else "INBOX_V1");
   Key : constant String := Prefix & ":" & Id;
   Domain : constant String := Prefix & "-v1:" & Identity (Item) & ":" & Id;
   Bytes : Unbounded_String;
   Limit : constant := 67_584;
begin
   if Id'Length /= 64 or else (for some C of Id => C not in '0' .. '9' | 'a' .. 'f')
     or else (Save and then Length (Data) not in 1 .. Limit)
   then
      Result := Make_Result (Invalid_Request, "invalid event identity or size");
      return;
   end if;
   if Save then Begin_Write (Item, Tx, Result); else Begin_Read (Item, Tx, Result); end if;
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, Key, Row, Status);
   if Database.Status.Is_Ok (Status) then
      if Row.Kind /= Event_Record or else not Row.Terminal or else Row.Generation /= 1
        or else Row.State /= Marker
      then
         Result := Make_Result (Incompatible_Contract, "unsupported immutable event");
      else
         Read_Blob (Item, Tx, Key, To_String (Row.Payload), Domain, Bytes, Result, Limit);
         if Result.Kind = Success then
            if Save and then Bytes /= Data then
               Result := Make_Result (Stale_Evidence, "event already has different evidence");
            else
               Data := Bytes;
            end if;
         end if;
      end if;
      Database.Transactions.Rollback (Tx);
      return;
   elsif Status.Code /= Database.Status.Not_Found or else not Save then
      Database.Transactions.Rollback (Tx);
      Result := (if Status.Code = Database.Status.Not_Found then Make_Result (Not_Found, "unknown event")
                 else Database_Failure (Status, "find immutable event"));
      return;
   end if;
   Row := (Internal_Id => Next, Kind => Event_Record, Entity_Key => To_Unbounded_String (Key),
           State => To_Unbounded_String (Marker), Terminal => True, Generation => 1,
           Payload => To_Unbounded_String (Blob_Reference (To_String (Data), Domain)));
   Next := Next + 1;
   Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Row);
   Store_Blob (Item, Tx, Key, To_String (Data), Next, Status);
   if Database.Status.Is_Ok (Status) then
      Status := Database.Transactions.Commit (Tx);
   else
      Database.Transactions.Rollback (Tx);
   end if;
   if Database.Status.Is_Ok (Status) then
      Item.Next_Id := Next;
      Result := Make_Result (Success);
   else
      Result := Database_Failure (Status, "commit immutable event");
   end if;
end Inbox_Event;
