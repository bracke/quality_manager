separate (Quality_Manager.Storage)
function To_Row (Item : Stored_Entity) return Database.Rows.Row is
   Row : Database.Rows.Row;
begin
   if Item.Generation > Interfaces.Unsigned_64 (Long_Long_Integer'Last) then
      raise Constraint_Error with "storage generation exceeds database range";
   end if;
   Database.Rows.Append (Row, Database.Values.From_Integer (Item.Internal_Id));
   Database.Rows.Append (Row, Database.Values.From_Text (Encode (Image (Item.Kind))));
   Database.Rows.Append (Row, Database.Values.From_Text (Encode (To_String (Item.Entity_Key))));
   Database.Rows.Append (Row, Database.Values.From_Text (Encode (To_String (Item.State))));
   Database.Rows.Append (Row, Database.Values.From_Text (Encode (To_String (Item.Payload))));
   Database.Rows.Append (Row, Database.Values.From_Boolean (Item.Terminal));
   Database.Rows.Append
     (Row, Database.Values.From_Long_Integer (Long_Long_Integer (Item.Generation)));
   return Row;
end To_Row;
