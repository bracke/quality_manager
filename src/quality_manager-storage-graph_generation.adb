separate (Quality_Manager.Storage)
procedure Graph_Generation
     (Item : in out Store; Generation : Positive; Save : Boolean;
      Data : in out Ada.Strings.Unbounded.Unbounded_String; Result : out Quality_Manager.Results.Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Status : Database.Status.Result;
   Row : Stored_Entity;
   Next : Positive := Item.Next_Id;
   Key : constant String := "portfolio-graph:" & Number_Image (Generation);
   Domain : constant String := Key & ":" & Identity (Item);
   Bytes : Unbounded_String;
   Limit : constant := 1_048_576;
   Invalid : exception;
begin
   if Save then
      if Length (Data) not in 1 .. Limit then
         Result := Make_Result (Invalid_Request, "graph exceeds storage bound");
         return;
      end if;
      Begin_Write (Item, Tx, Result);
   else
      Begin_Read (Item, Tx, Result);
   end if;
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, Key, Row, Status);
   if Database.Status.Is_Ok (Status) then
      if Row.Kind /= Metadata_Record or else not Row.Terminal
        or else Row.Generation /= Interfaces.Unsigned_64 (Generation)
        or else Row.State /= "PORTFOLIO_GRAPH_V1"
      then raise Invalid; end if;
      Read_Blob (Item, Tx, Key, To_String (Row.Payload), Domain, Bytes, Result, Limit);
      if Result.Kind /= Success or else (Save and then Bytes /= Data) then raise Invalid; end if;
      Database.Transactions.Rollback (Tx);
      Data := Bytes;
      return;
   end if;
   if not Save or else Status.Code /= Database.Status.Not_Found then raise Invalid; end if;
   if Generation > 1 then
      Find_In_Transaction (Item, Tx, "portfolio-graph:" & Number_Image (Generation - 1), Row, Status);
      if not Database.Status.Is_Ok (Status) or else Row.State /= "PORTFOLIO_GRAPH_V1"
        or else Row.Generation /= Interfaces.Unsigned_64 (Generation) - 1 or else not Row.Terminal
        or else Row.Kind /= Metadata_Record
      then raise Invalid; end if;
      declare
         Prior : constant String := To_String (Row.Entity_Key);
      begin
         Read_Blob (Item, Tx, Prior, To_String (Row.Payload), Prior & ":" & Identity (Item), Bytes, Result, Limit);
         if Result.Kind /= Success then raise Invalid; end if;
      end;
   end if;
   Row := (Internal_Id => Next, Kind => Metadata_Record, Entity_Key => To_Unbounded_String (Key),
           State => To_Unbounded_String ("PORTFOLIO_GRAPH_V1"), Terminal => True,
           Generation => Interfaces.Unsigned_64 (Generation),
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
      Result := Database_Failure (Status, "commit graph generation");
   end if;
exception
   when Invalid | Constraint_Error =>
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Invalid_Request, "missing, conflicting or damaged graph generation");
end Graph_Generation;
