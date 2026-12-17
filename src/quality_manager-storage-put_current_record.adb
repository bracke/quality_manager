separate (Quality_Manager.Storage)
procedure Put_Current_Record
     (Item   : in out Store;
      Value  : Stored_Entity;
      Result : out Operation_Result;
      Preserve_Metadata : Boolean) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx       : Database.Transactions.Transaction;
      Existing : Stored_Entity;
      Status   : Database.Status.Result;
      Updated  : Stored_Entity := Value;
      New_Row  : Boolean := False;
      function Update_Existing return Boolean is
      begin
         if Preserve_Metadata then
            Merge_Project_Observation (Existing, Updated, Result);
            if Result.Kind /= Success then return False; end if;
         end if;
         if Same_Current_Content (Existing, Updated) then
            Result := Make_Result (Success);
            return False;
         end if;
         Updated.Internal_Id := Existing.Internal_Id;
         Updated.Generation := Existing.Generation + 1;
         Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Updated);
         return True;
      end Update_Existing;
   begin
      if Qualification_Key (To_String (Value.Entity_Key)) then
         Result := Make_Result
           (Authorization_Required, "qualification evidence requires the complete predicate",
            "qm.storage.qualification");
         return;
      end if;
      if Value.Kind not in Cycle_Record | Project_Record | Campaign_Record | Campaign_Target_Record
        | Release_Record
      then
         Result := Make_Result
           (Authorization_Required, "record class is append-only", "qm.storage.current-kind");
         return;
      end if;
      Result := Validate_Entity (Value);
      if Result.Kind /= Success then
         return;
      end if;
      Begin_Write (Item, Tx, Result);
      if Result.Kind /= Success then
         return;
      end if;
      Find_In_Transaction (Item, Tx, To_String (Value.Entity_Key), Existing, Status);
      if Status.Code = Database.Status.Not_Found then
         Updated.Internal_Id := Item.Next_Id;
         New_Row := True;
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Updated);
      elsif not Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read current coordinator entity");
         return;
      elsif Existing.Kind /= Value.Kind or else Existing.Terminal then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Integrity_Error, "current entity kind mismatch", "qm.storage.current-conflict");
         return;
      else
         if not Update_Existing then
            Database.Transactions.Rollback (Tx);
            return;
         end if;
      end if;
      if Database.Status.Is_Ok (Status) then
         Status := Database.Transactions.Commit (Tx);
      else
         Database.Transactions.Rollback (Tx);
      end if;
      if Database.Status.Is_Ok (Status) then
         if New_Row then
            Item.Next_Id := Item.Next_Id + 1;
         end if;
         Result := Make_Result (Success);
      else
         Result := Database_Failure (Status, "persist current coordinator entity");
      end if;
   exception
      when Constraint_Error =>
         Result := Make_Result (Integrity_Error, "coordinator generation exhausted", "qm.storage.generation");
end Put_Current_Record;
