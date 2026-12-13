separate (Quality_Manager.Storage)
procedure Put
  (Item : in out Store; Value : Stored_Entity; Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Existing : Stored_Entity;
   Status : Database.Status.Result;
   New_Item : Stored_Entity := Value;
begin
   if Value.Kind = Candidate_Record or else Qualification_Key (To_String (Value.Entity_Key)) then
      Result := Make_Result
        (Authorization_Required, "candidate progress requires atomic evidence", "qm.storage.candidate-write");
      return;
   end if;
   Result := Validate_Entity (Value);
   if Result.Kind /= Success then return; end if;
   Begin_Write (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, To_String (Value.Entity_Key), Existing, Status);
   if Database.Status.Is_Ok (Status) then
      Database.Transactions.Rollback (Tx);
      Result :=
        (if Same (Existing, Value)
         then Make_Result (Success)
         else Make_Result (Integrity_Error, "entity key already has different content", "qm.storage.conflict"));
      return;
   elsif Status.Code /= Database.Status.Not_Found then
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "check existing coordinator entity");
      return;
   end if;
   New_Item.Internal_Id := Item.Next_Id;
   Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, New_Item);
   if Database.Status.Is_Ok (Status) then Status := Database.Transactions.Commit (Tx);
   else Database.Transactions.Rollback (Tx);
   end if;
   if Database.Status.Is_Ok (Status) then
      Item.Next_Id := Item.Next_Id + 1;
      Result := Make_Result (Success);
   else Result := Database_Failure (Status, "persist coordinator entity");
   end if;
exception
   when Constraint_Error =>
      Result := Make_Result (Integrity_Error, "coordinator identity space exhausted", "qm.storage.ids");
end Put;
