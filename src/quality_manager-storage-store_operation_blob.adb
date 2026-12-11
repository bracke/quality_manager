separate (Quality_Manager.Storage)
procedure Store_Operation_Blob
  (Item : in out Store; Tx : in out Database.Transactions.Transaction;
   Operation : Quality_Manager.Identities.Operation_Id; Kind : Operation_Binding_Kind;
   Value : String; Next_Id : in out Positive; Status : in out Database.Status.Result) is
   Hex : constant String := "0123456789abcdef";
   First : Positive := Value'First;
   Index : Positive := 1;
begin
   while First <= Value'Last and then Database.Status.Is_Ok (Status) loop
      declare
         Last : constant Positive := Positive'Min (First + 255, Value'Last);
         Bytes : String (1 .. 2 * (Last - First + 1));
         Cursor : Positive := 1;
         Chunk : Stored_Entity;
      begin
         for Position in First .. Last loop
            Bytes (Cursor) := Hex (Character'Pos (Value (Position)) / 16 + 1);
            Bytes (Cursor + 1) := Hex (Character'Pos (Value (Position)) mod 16 + 1);
            Cursor := Cursor + 2;
         end loop;
         Chunk :=
           (Internal_Id => Next_Id, Kind => Metadata_Record,
            Entity_Key => To_Unbounded_String
              (Operation_Key (Operation) & ":" & Binding_Name (Kind) & ":" & Number_Image (Index)),
            State => To_Unbounded_String ("JOURNAL_BLOB_V1"), Payload => To_Unbounded_String (Bytes),
            Terminal => True, Generation => 1);
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Chunk);
         Next_Id := Next_Id + 1;
         Index := Index + 1;
         First := Last + 1;
      end;
   end loop;
end Store_Operation_Blob;
