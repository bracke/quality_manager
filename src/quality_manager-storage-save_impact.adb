separate (Quality_Manager.Storage)
procedure Save_Impact
  (Item : in out Store; Project : Identities.Project_Key; Evidence : Qualification.Witness;
   Generation : Positive; Document : String; Result : out Results.Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Key : constant String := Impact_Key (Project, Evidence);
   Next : Positive := Item.Next_Id;
   Tx : Database.Transactions.Transaction;
   Status : Database.Status.Result;
   Row, Graph : Stored_Entity;
begin
   if Document'Length not in 1 .. 524_288 or else Generation = Positive'Last then
      Result := Make_Result (Resource_Limit, "consumer evidence exceeds bounds");
      return;
   end if;
   Begin_Write (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, Key, Row, Status);
   if Database.Status.Is_Ok (Status) then
      Check_Impact (Item, Tx, Project, Evidence, Result);
      Database.Transactions.Rollback (Tx);
      return;
   elsif Status.Code /= Database.Status.Not_Found then
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "read existing consumer evidence");
      return;
   end if;
   Find_In_Transaction (Item, Tx, "portfolio-graph:" & Number_Image (Generation), Graph, Status);
   if not Database.Status.Is_Ok (Status) then
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Not_Ready, "mandatory graph missing");
      return;
   end if;
   Row := (Internal_Id => Next, Kind => Metadata_Record, Entity_Key => To_Unbounded_String (Key),
           State => To_Unbounded_String ("PORTFOLIO_IMPACT_V1"), Terminal => True,
           Generation => Interfaces.Unsigned_64 (Generation),
           Payload => To_Unbounded_String (Blob_Reference (Document, Key & ":" & To_String (Graph.Payload))));
   Next := Next + 1;
   Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Row);
   Store_Blob (Item, Tx, Key, Document, Next, Status);
   if not Database.Status.Is_Ok (Status) then
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "store mandatory consumer report");
      return;
   end if;
   Check_Impact (Item, Tx, Project, Evidence, Result);
   if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
   Status := Database.Transactions.Commit (Tx);
   if Database.Status.Is_Ok (Status) then
      Item.Next_Id := Next;
   else
      Result := Database_Failure (Status, "commit mandatory consumer report");
   end if;
exception
   when Constraint_Error =>
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Resource_Limit, "consumer report storage exhausted");
end Save_Impact;
