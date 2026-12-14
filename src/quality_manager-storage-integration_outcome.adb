with Quality_Manager.Integration_Contexts;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Integrations.JSON_CLI;
with Quality_Manager.Integration_Contracts;

separate (Quality_Manager.Storage)
procedure Integration_Outcome
  (Item : in out Store; Operation : String; Payload : in out Unbounded_String;
   Writing : Boolean; Result : out Operation_Result) is
   Context_Payload, Retained : Unbounded_String;
   Context : Quality_Manager.Integration_Contexts.Context;
   Native : Quality_Manager.Integrations.JSON_CLI.Response;
   Outcome : Quality_Manager.Integrations.Runner.Qualified_Outcome;

   procedure Check_Native (Value : Unbounded_String) is
   begin
      Native := (Status => Make_Result (Success), Document => Value, others => <>);
      Quality_Manager.Integrations.Runner.Decode_Qualified_Outcome (Native, Context.Native, Outcome, Result);
   end Check_Native;

   procedure Persist is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx : Database.Transactions.Transaction;
      Existing, Admission, Row, Journal : Stored_Entity;
      Authorization : Unbounded_String;
      Status : Database.Status.Result;
      Next_Id : Positive := Item.Next_Id;
      Key : constant String := "integration-outcome:" & Operation;
      Domain : constant String := "qualified-integration-outcome-v1";

      procedure Check_Journal is
      begin
         Find_In_Transaction
           (Item, Tx, Operation_Key (Quality_Manager.Identities.Operation_Identity
              ("qualified-native-integration-v1", Operation)), Journal, Status);
         if not Database.Status.Is_Ok (Status) then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read journaled qualified integration");
         elsif Journal.Kind /= Journal_Record or else To_String (Journal.State) not in
           "INVOKING" | "RECONCILING" | "COMMITTED"
         then
            Database.Transactions.Rollback (Tx);
            Result := Make_Result
              (Not_Ready, "qualified integration has not been invoked", "qm.integration.not-invoked");
         end if;
      end Check_Journal;

      procedure Check_Admission is
      begin
         Find_In_Transaction (Item, Tx, "integration-authorization:" & Operation, Admission, Status);
         if not Database.Status.Is_Ok (Status) then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read historical integration admission");
            return;
         elsif Admission.Kind /= Event_Record or else not Admission.Terminal or else Admission.Generation = 0 then
            Database.Transactions.Rollback (Tx);
            Result := Make_Result
              (Integrity_Error, "integration admission headers disagree", "qm.integration.admission");
            return;
         end if;
         Read_Blob (Item, Tx, "integration-authorization:" & Operation & ":payload", To_String (Admission.Payload),
                    "qualified-integration-authorization-v1", Authorization, Result);
         if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
         declare
            Issued : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Value (To_String (Admission.State));
            Identity : constant String := Quality_Manager.Identities.Canonical_Digest
              ([Quality_Manager.Identities.Text_Value ("qm-qualified-integration-authorization-v1"),
                Quality_Manager.Identities.Text_Value
                  (Quality_Manager.Integration_Contracts.Request_Digest (Context.Native)),
                Quality_Manager.Identities.Number_Value (Issued),
                Quality_Manager.Identities.Number_Value (Admission.Generation)]);
         begin
            if Ada.Strings.Fixed.Trim (Issued'Image, Ada.Strings.Both) /= To_String (Admission.State)
              or else To_String (Authorization) /= Quality_Manager.Integration_Contracts.Encode_Authorization
              (Context.Native, Issued, Admission.Generation, Identity)
            then
               Database.Transactions.Rollback (Tx);
               Result := Make_Result
                 (Integrity_Error, "historical authority binding differs", "qm.integration.admission");
               return;
            end if;
         end;
      end Check_Admission;

      procedure Check_Replay (Handled : out Boolean) is
      begin
         Handled := True;
         Find_In_Transaction (Item, Tx, Key, Existing, Status);
         if Database.Status.Is_Ok (Status) then
            if Existing.Kind /= Event_Record or else not Existing.Terminal or else Existing.Generation /= 1
              or else To_String (Existing.State) /= Domain
            then
               Result := Make_Result
                 (Integrity_Error, "integration outcome headers disagree", "qm.integration.outcome-header");
            else
               Read_Blob (Item, Tx, Key & ":payload", To_String (Existing.Payload), Domain, Retained, Result, 65_536);
            end if;
            Database.Transactions.Rollback (Tx);
            if Result.Kind = Success and then Writing and then Payload /= Retained then
               Result := Make_Result
                 (Integrity_Error, "integration outcome is immutable", "qm.integration.outcome-replay");
            end if;
            return;
         elsif Status.Code /= Database.Status.Not_Found or else not Writing then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read exact integration outcome");
            return;
         end if;
         Handled := False;
      end Check_Replay;

      procedure Commit_Outcome is
      begin
         Row :=
           (Internal_Id => Next_Id, Kind => Event_Record, Entity_Key => To_Unbounded_String (Key),
            State => To_Unbounded_String (Domain),
            Payload => To_Unbounded_String (Blob_Reference (To_String (Payload), Domain)),
            Terminal => True, Generation => 1);
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Row);
         Next_Id := Next_Id + 1;
         Store_Blob (Item, Tx, Key & ":payload", To_String (Payload), Next_Id, Status);
         if Database.Status.Is_Ok (Status) then Status := Database.Transactions.Commit (Tx);
         else Database.Transactions.Rollback (Tx);
         end if;
         if Database.Status.Is_Ok (Status) then
            Item.Next_Id := Next_Id;
            Retained := Payload;
            Result := Make_Result (Success);
         else Result := Database_Failure (Status, "retain immutable qualified integration outcome");
         end if;
      end Commit_Outcome;
      Handled : Boolean;
   begin
      if Writing then Begin_Write (Item, Tx, Result); else Begin_Read (Item, Tx, Result); end if;
      if Result.Kind /= Success then return; end if;
      if not Writing then
         Find_In_Transaction (Item, Tx, Key, Existing, Status);
         if not Database.Status.Is_Ok (Status) then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read exact integration outcome");
            return;
         end if;
      end if;
      Check_Journal;
      if Result.Kind /= Success then return; end if;
      Check_Admission;
      if Result.Kind /= Success then return; end if;
      Check_Replay (Handled);
      if Handled then return; end if;
      Commit_Outcome;
   exception
      when Constraint_Error =>
         Database.Transactions.Rollback (Tx);
         Result := Make_Result
           (Integrity_Error, "historical integration admission is invalid", "qm.integration.admission");
   end Persist;
begin
   if Writing and then Length (Payload) not in 1 .. 65_536 then
      Result := Make_Result
        (Resource_Limit, "native integration outcome exceeds bound", "qm.integration.outcome-limit");
      return;
   end if;
   Read_Integration_Context (Item, Operation, Context_Payload, Result);
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Integration_Contexts.Decode
     (To_String (Context_Payload), Context, Result, Historical => True);
   if Result.Kind /= Success then return; end if;
   if Writing then Check_Native (Payload); end if;
   if Result.Kind /= Success then return; end if;
   Persist;
   if Result.Kind /= Success then return; end if;
   Check_Native (Retained);
   if Result.Kind = Success then Payload := Retained; else Payload := Null_Unbounded_String; end if;
end Integration_Outcome;
