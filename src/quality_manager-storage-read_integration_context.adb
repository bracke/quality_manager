with Quality_Manager.Integration_Contexts;

separate (Quality_Manager.Storage)
procedure Read_Integration_Context
  (Item : in out Store; Operation : String; Context : out Unbounded_String; Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Row : Stored_Entity;
   Status : Database.Status.Result;
   Key : constant String := "integration-context:" & Operation;
begin
   Context := Null_Unbounded_String;
   Begin_Read (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, Key, Row, Status);
   if not Database.Status.Is_Ok (Status) then
      Result := Database_Failure (Status, "read independently prepared integration context");
   elsif Row.Kind /= Event_Record or else not Row.Terminal or else Row.Generation /= 1
     or else To_String (Row.State) /= "integration-context-v1"
   then
      Result := Make_Result (Integrity_Error, "integration context headers disagree", "qm.integration.context-header");
   else
      Read_Blob (Item, Tx, Key & ":payload", To_String (Row.Payload), "integration-context-v1",
                 Context, Result, Quality_Manager.Integration_Contexts.Maximum_Bytes);
   end if;
   Database.Transactions.Rollback (Tx);
end Read_Integration_Context;
