with Quality_Manager.Recovery_Contexts;
with Quality_Manager.Recovery_Contracts;

separate (Quality_Manager.Storage)
procedure Read_Recovery_Authorization
  (Item : in out Store; Operation : String; Reply, Authorization_Id : out Unbounded_String;
   Result : out Operation_Result) is
   Context : Quality_Manager.Recovery_Contexts.Context;
   Payload : Unbounded_String;

   procedure Read_Decision is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx : Database.Transactions.Transaction;
      Row : Stored_Entity;
      Status : Database.Status.Result;
      Key : constant String := "recovery-authorization:" & Operation;
      Decision : Unbounded_String;
      Issued : Interfaces.Unsigned_64;
      use Quality_Manager.Identities;
   begin
      Begin_Read (Item, Tx, Result);
      if Result.Kind /= Success then return; end if;
      Find_In_Transaction (Item, Tx, Key, Row, Status);
      if not Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read historical recovery authorization");
         return;
      end if;
      Issued := Interfaces.Unsigned_64'Value (To_String (Row.State));
      if Row.Kind /= Event_Record or else not Row.Terminal or else Issued = 0
        or else Row.Generation <= Issued or else Row.Generation - Issued > 300
        or else Ada.Strings.Fixed.Trim (Issued'Image, Ada.Strings.Both) /= To_String (Row.State)
      then raise Constraint_Error; end if;
      Read_Blob (Item, Tx, Key & ":payload", To_String (Row.Payload), "qualified-recovery-authorization-v1",
                 Decision, Result);
      Database.Transactions.Rollback (Tx);
      if Result.Kind /= Success then return; end if;
      declare
         Id : constant String := Canonical_Digest
           ([Text_Value ("qm-qualified-recovery-authorization-v1"),
             Text_Value (Quality_Manager.Recovery_Contracts.Request_Digest (Context.Native)),
             Number_Value (Issued), Number_Value (Row.Generation)]);
      begin
         if To_String (Decision) /= Quality_Manager.Recovery_Contracts.Encode_Authorization
           (Context.Native, Issued, Row.Generation, Id)
         then raise Constraint_Error; end if;
         Reply := Decision;
         Authorization_Id := To_Unbounded_String (Id);
      end;
   exception
      when Constraint_Error =>
         Database.Transactions.Rollback (Tx);
         Result := Make_Result
           (Integrity_Error, "historical recovery authorization differs", "qm.recovery.historical-authorization");
   end Read_Decision;
begin
   Reply := Null_Unbounded_String;
   Authorization_Id := Null_Unbounded_String;
   Read_Recovery_Context (Item, Operation, Payload, Result);
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Recovery_Contexts.Decode (To_String (Payload), Context, Result);
   if Result.Kind /= Success then return; end if;
   if To_String (Context.Native (Quality_Manager.Recovery_Contracts.Recovery_Operation)) /= Operation then
      Result := Make_Result (Integrity_Error, "recovery context operation differs", "qm.recovery.historical-context");
      return;
   end if;
   Read_Decision;
end Read_Recovery_Authorization;
