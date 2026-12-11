separate (Quality_Manager.Storage)
procedure Store_Operation_Blob
  (Item : in out Store; Tx : in out Database.Transactions.Transaction;
   Operation : Quality_Manager.Identities.Operation_Id; Kind : Operation_Binding_Kind;
   Value : String; Next_Id : in out Positive; Status : in out Database.Status.Result) is
begin
   Store_Blob (Item, Tx, Operation_Key (Operation) & ":" & Binding_Name (Kind), Value, Next_Id, Status);
end Store_Operation_Blob;
