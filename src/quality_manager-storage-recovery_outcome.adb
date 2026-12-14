with Quality_Manager.Integration_Contexts;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Integrations.JSON_CLI;
with Quality_Manager.Recovery_Contexts;
with Quality_Manager.Recovery_Contracts;

separate (Quality_Manager.Storage)
procedure Recovery_Outcome
  (Item : in out Store; Operation : String; Payload : in out Unbounded_String; Exit_Status : in out Integer;
   Writing : Boolean; Result : out Operation_Result) is
   package C renames Quality_Manager.Recovery_Contracts;
   Context : Quality_Manager.Recovery_Contexts.Context;
   Original : Quality_Manager.Integration_Contexts.Context;
   Native_Outcome : Quality_Manager.Integrations.Runner.Recovery_Outcome;
   Context_Payload, Original_Payload, Authorization, Authorization_Id, Retained : Unbounded_String;
   Journal_State : Unbounded_String;
   Domain : constant String := "qualified-recovery-outcome-v1";
   Key : constant String := "recovery-outcome:" & Operation;

   procedure Check_Native (Raw : String; Code : Integer) is
   begin
      if Code not in 0 | 6 or else Raw'Length not in 1 .. 65_536 then
         Result := Make_Result
           (Integrity_Error, "native recovery transport is invalid", "qm.recovery.outcome-transport");
         return;
      end if;
      Quality_Manager.Integrations.Runner.Decode_Recovery_Outcome
        ((Status => Make_Result (if Code = 0 then Success else Negative_Result), Exit_Status => Code,
          Document => To_Unbounded_String (Raw), others => <>),
         Context.Native, Original.Native, To_String (Authorization_Id), Native_Outcome, Result);
   end Check_Native;

   procedure Persist is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx : Database.Transactions.Transaction;
      Row, Journal : Stored_Entity;
      Status : Database.Status.Result;
      Next_Id : Positive := Item.Next_Id;
      Exact : constant String := Ada.Strings.Fixed.Trim (Exit_Status'Image, Ada.Strings.Both) & ASCII.LF
        & To_String (Payload);

      procedure Read_Journal is
      begin
         Find_In_Transaction
           (Item, Tx, Operation_Key (Quality_Manager.Identities.Operation_Identity
              ("qualified-native-recovery-v1", Operation)), Journal, Status);
         if not Database.Status.Is_Ok (Status) then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read journaled native recovery");
         elsif Journal.Kind /= Journal_Record or else To_String (Journal.State) not in
           "INVOKING" | "RECONCILING" | "COMMITTED" | "ABORTED" | "NEEDS_INTERVENTION"
         then
            Database.Transactions.Rollback (Tx);
            Result := Make_Result (Not_Ready, "qualified recovery has not been invoked", "qm.recovery.not-invoked");
         else
            Journal_State := Journal.State;
         end if;
      end Read_Journal;

      procedure Read_Existing (Handled : out Boolean) is
      begin
         Handled := True;
         Find_In_Transaction (Item, Tx, Key, Row, Status);
         if Database.Status.Is_Ok (Status) then
            if Row.Kind /= Event_Record or else not Row.Terminal or else Row.Generation /= 1
              or else To_String (Row.State) /= Domain
            then
               Result := Make_Result
                 (Integrity_Error, "recovery outcome headers disagree", "qm.recovery.outcome-header");
            else
               Read_Blob (Item, Tx, Key & ":payload", To_String (Row.Payload), Domain, Retained, Result, 65_539);
            end if;
            Database.Transactions.Rollback (Tx);
            if Result.Kind = Success and then Writing and then To_String (Retained) /= Exact then
               Result := Make_Result
                 (Integrity_Error, "native recovery outcome is immutable", "qm.recovery.outcome-replay");
            end if;
         elsif Status.Code /= Database.Status.Not_Found or else not Writing then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read exact recovery outcome");
         else
            Handled := False;
         end if;
      end Read_Existing;

      Handled : Boolean;
   begin
      if Writing then Begin_Write (Item, Tx, Result); else Begin_Read (Item, Tx, Result); end if;
      if Result.Kind /= Success then return; end if;
      if not Writing then
         Find_In_Transaction (Item, Tx, Key, Row, Status);
         if not Database.Status.Is_Ok (Status) then
            Database.Transactions.Rollback (Tx);
            Result := Database_Failure (Status, "read exact recovery outcome");
            return;
         end if;
      end if;
      Read_Journal;
      if Result.Kind /= Success then return; end if;
      Read_Existing (Handled);
      if Handled then return; end if;
      if To_String (Journal_State) in "COMMITTED" | "ABORTED" | "NEEDS_INTERVENTION" then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result
           (Integrity_Error, "terminal recovery journal lacks its original outcome", "qm.recovery.outcome-missing");
         return;
      end if;
      Row :=
        (Internal_Id => Next_Id, Kind => Event_Record, Entity_Key => To_Unbounded_String (Key),
         State => To_Unbounded_String (Domain), Payload => To_Unbounded_String (Blob_Reference (Exact, Domain)),
         Terminal => True, Generation => 1);
      Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Row);
      Next_Id := Next_Id + 1;
      Store_Blob (Item, Tx, Key & ":payload", Exact, Next_Id, Status);
      if Database.Status.Is_Ok (Status) then Status := Database.Transactions.Commit (Tx);
      else Database.Transactions.Rollback (Tx);
      end if;
      if Database.Status.Is_Ok (Status) then
         Item.Next_Id := Next_Id;
         Retained := To_Unbounded_String (Exact);
         Result := Make_Result (Success);
      else Result := Database_Failure (Status, "retain immutable qualified recovery outcome");
      end if;
   end Persist;

   procedure Read_Bindings is
   begin
      Read_Recovery_Context (Item, Operation, Context_Payload, Result);
      if Result.Kind /= Success then return; end if;
      Quality_Manager.Recovery_Contexts.Decode (To_String (Context_Payload), Context, Result);
      if Result.Kind /= Success then return; end if;
      Read_Integration_Context (Item, To_String (Context.Native (C.Integration_Operation)), Original_Payload, Result);
      if Result.Kind /= Success then return; end if;
      Quality_Manager.Integration_Contexts.Decode
        (To_String (Original_Payload), Original, Result, Historical => True);
      if Result.Kind /= Success then return; end if;
      Read_Recovery_Authorization (Item, Operation, Authorization, Authorization_Id, Result);
   end Read_Bindings;

   procedure Decode_Retained is
      Raw : constant String := To_String (Retained);
      Cut : constant Natural := Ada.Strings.Fixed.Index (Raw, String'(1 => ASCII.LF));
      Code : Integer;
   begin
      if Cut /= Raw'First + 1 or else Raw (Raw'First) not in '0' | '6' then raise Constraint_Error; end if;
      Code := Integer'Value (Raw (Raw'First .. Cut - 1));
      Check_Native (Raw (Cut + 1 .. Raw'Last), Code);
      if Result.Kind = Success and then To_String (Journal_State) in "COMMITTED" | "ABORTED" | "NEEDS_INTERVENTION" then
         declare
            use type Quality_Manager.Integrations.Runner.Restoration_State;
            State : constant String :=
              (case Native_Outcome.State is
                  when Quality_Manager.Integrations.Runner.Restored => "COMMITTED",
                  when Quality_Manager.Integrations.Runner.Aborted => "ABORTED",
                  when others => "NEEDS_INTERVENTION");
         begin
            if To_String (Journal_State) /= State then
               Result := Make_Result
                 (Integrity_Error, "recovery journal contradicts its native outcome", "qm.recovery.outcome-journal");
            end if;
         end;
      end if;
      if Result.Kind = Success then
         Payload := To_Unbounded_String (Raw (Cut + 1 .. Raw'Last));
         Exit_Status := Code;
      else
         Payload := Null_Unbounded_String;
         Exit_Status := -1;
      end if;
   end Decode_Retained;
begin
   Read_Bindings;
   if Result.Kind /= Success then return; end if;
   if Writing then Check_Native (To_String (Payload), Exit_Status); end if;
   if Result.Kind /= Success then return; end if;
   Persist;
   if Result.Kind /= Success then return; end if;
   Decode_Retained;
exception
   when Constraint_Error =>
      Payload := Null_Unbounded_String;
      Exit_Status := -1;
      Result := Make_Result (Integrity_Error, "recovery outcome framing differs", "qm.recovery.outcome-framing");
end Recovery_Outcome;
