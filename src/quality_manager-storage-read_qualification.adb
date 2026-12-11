separate (Quality_Manager.Storage)
procedure Read_Qualification
  (Item : in out Store; Digest : String; Payload : out Unbounded_String; Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
begin
   Payload := Null_Unbounded_String;
   Begin_Read (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Read_Qualification_In_Transaction (Item, Tx, Digest, "", Payload, Result);
   Database.Transactions.Rollback (Tx);
end Read_Qualification;
