separate (Quality_Manager.Storage)
procedure Put
  (Item : in out Store; Value : Stored_Entity; Result : out Operation_Result;
   Source_Binding : String := ""; Insert_Only : Boolean := False) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Existing : Stored_Entity;
   Status : Database.Status.Result;
   New_Item : Stored_Entity := Value;
   Next_Id : Positive;
   function Conflict return String is
      function Fingerprint (Row : Stored_Entity) return String is
         Data : Unbounded_String;
      begin
         Frames.Put (Data, Row.Kind'Image);
         Frames.Put (Data, To_String (Row.Entity_Key));
         Frames.Put (Data, Row.Generation'Image);
         Frames.Put (Data, To_String (Row.State));
         Frames.Put (Data, To_String (Row.Payload));
         Frames.Put (Data, Row.Terminal'Image);
         return GNAT.SHA256.Digest (To_String (Data));
      end Fingerprint;
   begin
      return "entity key already has different content kind=" & Existing.Kind'Image
        & " proposed=" & Value.Kind'Image & " key_sha256=" & GNAT.SHA256.Digest (To_String (Value.Entity_Key))
        & " generation=" & Existing.Generation'Image & " proposed_generation=" & Value.Generation'Image
        & " changed=" & (if Existing.State /= Value.State then "state " else "")
        & (if Existing.Payload /= Value.Payload then "payload " else "")
        & (if Existing.Terminal /= Value.Terminal then "terminal " else "")
        & (if Existing.Kind /= Value.Kind then "kind " else "")
        & (if Existing.Generation /= Value.Generation then "generation " else "")
        & "stored_sha256=" & Fingerprint (Existing) & " proposed_sha256=" & Fingerprint (Value);
   end Conflict;

   procedure Bind_Source (Allow_Create : Boolean := True) is
      Reference : constant String := Quality_Manager.Source_Bindings.Reference (Source_Binding);
      Key : constant String := "source-binding:" & Reference;
      Binding_Row : Stored_Entity;
      Previous : Unbounded_String;
   begin
      if Source_Binding = "" then return; end if;
      if Value.Kind /= Work_Item_Record then
         Status := Database.Status.Failure (Database.Status.Invalid_Argument, "binding requires work record");
         return;
      end if;
      Find_In_Transaction (Item, Tx, Key, Binding_Row, Status);
      if Database.Status.Is_Ok (Status) then
         Read_Blob (Item, Tx, Key & ":payload", To_String (Binding_Row.Payload),
                    "owner-source-binding-v1", Previous, Result, Maximum => 16_384);
         if Result.Kind /= Success or else To_String (Previous) /= Source_Binding or else
           Binding_Row.Kind /= Metadata_Record or else To_String (Binding_Row.State) /= "SOURCE_BINDING_V1"
           or else not Binding_Row.Terminal or else Binding_Row.Generation /= 1
         then
            Status := Database.Status.Failure (Database.Status.Invalid_Argument, "source binding differs");
         end if;
      elsif Status.Code = Database.Status.Not_Found and then Allow_Create then
         Status := Database.Status.Success;
         Store_Blob (Item, Tx, Key & ":payload", Source_Binding, Next_Id, Status);
         if not Database.Status.Is_Ok (Status) then return; end if;
         Binding_Row :=
           (Internal_Id => Next_Id, Kind => Metadata_Record, Entity_Key => To_Unbounded_String (Key),
            State => To_Unbounded_String ("SOURCE_BINDING_V1"),
            Payload => To_Unbounded_String (Blob_Reference (Source_Binding, "owner-source-binding-v1")),
            Terminal => True, Generation => 1);
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Binding_Row);
         Next_Id := Next_Id + 1;
      end if;
   end Bind_Source;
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
      if Insert_Only then
         Result := Make_Result (Not_Ready, "immutable key already claimed");
      elsif Same (Existing, Value) then
         Bind_Source (Allow_Create => False);
         Result := (if Database.Status.Is_Ok (Status) then Make_Result (Success)
                    else Database_Failure (Status, "check immutable work source binding"));
      else
         Result := Make_Result (Integrity_Error, Conflict, "qm.storage.conflict");
      end if;
      Database.Transactions.Rollback (Tx);
      return;
   elsif Status.Code /= Database.Status.Not_Found then
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "check existing coordinator entity");
      return;
   end if;
   Next_Id := Item.Next_Id;
   Status := Database.Status.Success;
   Bind_Source;
   if Database.Status.Is_Ok (Status) then
      New_Item.Internal_Id := Next_Id;
      Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, New_Item);
   end if;
   if Database.Status.Is_Ok (Status) then Status := Database.Transactions.Commit (Tx);
   else Database.Transactions.Rollback (Tx);
   end if;
   if Database.Status.Is_Ok (Status) then
      Item.Next_Id := Next_Id + 1;
      Result := Make_Result (Success);
   else Result := Database_Failure (Status, "persist coordinator entity");
   end if;
exception
   when Constraint_Error =>
      Result := Make_Result (Integrity_Error, "coordinator identity space exhausted", "qm.storage.ids");
end Put;
