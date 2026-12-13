separate (Quality_Manager.Storage)
procedure Read_Source_Binding
  (Item : in out Store; Reference : String; Payload : out Unbounded_String;
   Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Row : Stored_Entity;
   Status : Database.Status.Result;
begin
   Payload := Null_Unbounded_String;
   if Reference'Length /= 64 or else
     (for some Byte of Reference => Byte not in '0' .. '9' | 'a' .. 'f')
   then
      Result := Make_Result (Integrity_Error, "invalid source binding address", "qm.sources.reference");
      return;
   end if;
   Begin_Read (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, "source-binding:" & Reference, Row, Status);
   if not Database.Status.Is_Ok (Status) then
      Result := Database_Failure (Status, "read immutable owner source binding");
   elsif Row.Kind /= Metadata_Record or else To_String (Row.State) /= "SOURCE_BINDING_V1"
     or else not Row.Terminal or else Row.Generation /= 1
   then
      Result := Make_Result (Integrity_Error, "invalid source binding record", "qm.sources.reference-record");
   else
      Read_Blob (Item, Tx, "source-binding:" & Reference & ":payload", To_String (Row.Payload),
                 "owner-source-binding-v1", Payload, Result, Maximum => 16_384);
      if Result.Kind = Success and then
        Quality_Manager.Source_Bindings.Reference (To_String (Payload)) /= Reference
      then
         Payload := Null_Unbounded_String;
         Result := Make_Result (Integrity_Error, "source binding content changed", "qm.sources.reference-hash");
      end if;
   end if;
   Database.Transactions.Rollback (Tx);
end Read_Source_Binding;
