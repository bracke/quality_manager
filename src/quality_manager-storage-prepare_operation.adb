separate (Quality_Manager.Storage)
procedure Prepare_Operation
  (Item : in out Store; Operation : Quality_Manager.Identities.Operation_Id;
   Operation_Kind, Intent, External_Id : String; Result : out Operation_Result;
   Request_Binding : String := ""; Request_Context : String := "") is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Status : Database.Status.Result;
   Existing : Stored_Entity;
   Next_Id : Positive := Item.Next_Id;
   Record_Item : Stored_Entity;
begin
   if Request_Binding'Length > 16_384
     or else (for some Byte of Request_Binding => Byte in ASCII.LF | ASCII.CR | ASCII.NUL)
     or else Request_Context'Length > 16_384
     or else (for some Byte of Request_Context => Byte in ASCII.LF | ASCII.CR | ASCII.NUL)
   then
      Result := Make_Result (Invalid_Request, "invalid journal request binding", "qm.journal.binding");
      return;
   end if;
   Record_Item :=
     (Internal_Id => 1, Kind => Journal_Record,
      Entity_Key => To_Unbounded_String (Operation_Key (Operation)),
      State => To_Unbounded_String (Quality_Manager.Journal.Journal_State'Image (Quality_Manager.Journal.Prepared)),
      Payload => To_Unbounded_String
        ("kind=" & Operation_Kind & ASCII.LF & "intent=" & Intent & ASCII.LF & "external_id=" & External_Id
         & (if Request_Binding = "" then "" else
              ASCII.LF & "request_binding=" & Binding_Reference (Request_Binding, Producer_Request))
         & (if Request_Context = "" then "" else
              ASCII.LF & "request_context=" & Binding_Reference (Request_Context, Caller_Context))),
      Terminal => False, Generation => 1);
   Result := Validate_Entity (Record_Item);
   if Result.Kind /= Success then return; end if;
   Begin_Write (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, Operation_Key (Operation), Existing, Status);
   if Database.Status.Is_Ok (Status) then
      Database.Transactions.Rollback (Tx);
      Result := (if Same (Existing, Record_Item) then Make_Result (Success) else
                   Make_Result (Integrity_Error, "operation already has another intent", "qm.journal.conflict"));
      return;
   elsif Status.Code /= Database.Status.Not_Found then
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "check assessment intent");
      return;
   end if;
   Record_Item.Internal_Id := Next_Id;
   Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Record_Item);
   Next_Id := Next_Id + 1;
   Store_Operation_Blob (Item, Tx, Operation, Producer_Request, Request_Binding, Next_Id, Status);
   Store_Operation_Blob (Item, Tx, Operation, Caller_Context, Request_Context, Next_Id, Status);
   if Database.Status.Is_Ok (Status) then Status := Database.Transactions.Commit (Tx);
   else Database.Transactions.Rollback (Tx);
   end if;
   if Database.Status.Is_Ok (Status) then Item.Next_Id := Next_Id; Result := Make_Result (Success);
   else Result := Database_Failure (Status, "persist assessment intent and bindings");
   end if;
exception
   when Constraint_Error =>
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Integrity_Error, "assessment intent exceeds storage bounds", "qm.journal.bounds");
end Prepare_Operation;
