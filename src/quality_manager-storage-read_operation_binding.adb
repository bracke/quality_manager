separate (Quality_Manager.Storage)
procedure Read_Operation_Binding
  (Item : in out Store; Operation : Quality_Manager.Identities.Operation_Id;
   Kind : Operation_Binding_Kind; Value : out Unbounded_String; Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Status : Database.Status.Result;
   Journal : Stored_Entity;
   Reference : Unbounded_String;
   Prefix : constant String := Binding_Name (Kind) & "=";
   Invalid_Binding : exception;

   procedure Find_Reference is
      Payload : constant String := To_String (Journal.Payload);
      First : Positive := Payload'First;
      Found : Boolean := False;
   begin
      while First <= Payload'Last loop
         declare
            Last : Natural := Ada.Strings.Fixed.Index (Payload, String'(1 => ASCII.LF), From => First);
         begin
            if Last = 0 then Last := Payload'Last + 1; end if;
            if Last - First >= Prefix'Length
              and then Payload (First .. First + Prefix'Length - 1) = Prefix
            then
               if Found then raise Invalid_Binding; end if;
               Found := True;
               Reference := To_Unbounded_String (Payload (First + Prefix'Length .. Last - 1));
            end if;
            First := Last + 1;
         end;
      end loop;
   end Find_Reference;
begin
   Value := Null_Unbounded_String;
   Begin_Read (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, Operation_Key (Operation), Journal, Status);
   if not Database.Status.Is_Ok (Status) then
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "load operation binding");
      return;
   end if;
   if Journal.Kind /= Journal_Record then raise Invalid_Binding; end if;
   Find_Reference;
   Read_Blob (Item, Tx, Operation_Key (Operation) & ":" & Binding_Name (Kind),
              To_String (Reference), Binding_Name (Kind), Value, Result);
   Database.Transactions.Rollback (Tx);
   if Result.Kind /= Success then
      Result := Make_Result (Integrity_Error, "missing or changed immutable operation binding", "qm.journal.binding");
   end if;
exception
   when Invalid_Binding | Constraint_Error =>
      Database.Transactions.Rollback (Tx);
      Value := Null_Unbounded_String;
      Result := Make_Result (Integrity_Error, "missing or changed immutable operation binding", "qm.journal.binding");
end Read_Operation_Binding;
