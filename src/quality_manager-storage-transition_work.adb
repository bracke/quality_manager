separate (Quality_Manager.Storage)
procedure Transition_Work
  (Item           : in out Store;
   Work_Key       : String;
   Expected_State : Quality_Manager.Model.Work_State;
   New_State      : Quality_Manager.Model.Work_State;
   Event_Key      : String;
   Cause          : String;
   Evidence       : String;
   Result         : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx       : Database.Transactions.Transaction;
   Work     : Stored_Entity;
   Existing : Stored_Entity;
   Event    : Stored_Entity;
   Typed_Work : Quality_Manager.Storage.Schema.Work_Item;
   Status   : Database.Status.Result;
   Expected : constant String := Quality_Manager.Model.Work_State'Image (Expected_State);

   procedure Check_Candidate_Access is
   begin
      Find_In_Transaction (Item, Tx, "candidate:" & Work_Key, Existing, Status);
      if Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Not_Ready, "candidate progress requires atomic evidence", "qm.transition.candidate");
         return;
      elsif Status.Code /= Database.Status.Not_Found then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "check candidate progress");
         return;
      end if;
      if Expected_State = Quality_Manager.Model.Executing
        and then New_State = Quality_Manager.Model.Awaiting_Assessment
      then
         Quality_Manager.Storage.Decoding.Decode_Work (Work, Typed_Work, Result);
         if Result.Kind /= Success or else Length (Typed_Work.Improve_Task_Id) > 0 then
            Database.Transactions.Rollback (Tx);
            Result := Make_Result
              (Not_Ready, "remediation requires candidate qualification", "qm.transition.unqualified");
            return;
         end if;
      end if;
   end Check_Candidate_Access;
begin
   if New_State in Quality_Manager.Model.Awaiting_Candidate | Quality_Manager.Model.Candidate_Assessing
     | Quality_Manager.Model.Candidate_Verifying | Quality_Manager.Model.Candidate_Qualified
     | Quality_Manager.Model.Awaiting_Integration
   then
      Result := Make_Result
        (Not_Ready, "candidate progress requires atomic evidence", "qm.transition.candidate-evidence");
      return;
   end if;
   Begin_Write (Item, Tx, Result);
   if Result.Kind /= Success then
      return;
   end if;
   Find_In_Transaction (Item, Tx, Work_Key, Work, Status);
   if not Database.Status.Is_Ok (Status) then
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "load work item for transition");
      return;
   elsif Work.Kind /= Work_Item_Record or else To_String (Work.State) /= Expected then
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Invalid_Request, "work item state precondition failed", "qm.transition.stale");
      return;
   end if;
   Result := Quality_Manager.Transitions.Validate (Expected_State, New_State);
   if Result.Kind /= Success then
      Database.Transactions.Rollback (Tx);
      return;
   end if;
   Check_Candidate_Access;
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, Event_Key, Existing, Status);
   if Database.Status.Is_Ok (Status) then
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Integrity_Error, "event identity already exists", "qm.event.duplicate");
      return;
   elsif Status.Code /= Database.Status.Not_Found then
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "check transition event identity");
      return;
   end if;

   Work.State := To_Unbounded_String (Quality_Manager.Model.Work_State'Image (New_State));
   Work.Terminal := Quality_Manager.Transitions.Is_Terminal (New_State);
   Work.Generation := Work.Generation + 1;
   Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Work);
   Event :=
     (Internal_Id => Item.Next_Id,
      Kind => Event_Record,
      Entity_Key => To_Unbounded_String (Event_Key),
      State => To_Unbounded_String (Expected & "->" & Quality_Manager.Model.Work_State'Image (New_State)),
      Payload => To_Unbounded_String ("cause=" & Cause & ASCII.LF & "evidence=" & Evidence),
      Terminal => True,
      Generation => 1);
   if Database.Status.Is_Ok (Status) then
      Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Event);
   end if;
   if Database.Status.Is_Ok (Status) then
      Status := Database.Transactions.Commit (Tx);
   else
      Database.Transactions.Rollback (Tx);
   end if;
   if Database.Status.Is_Ok (Status) then
      Item.Next_Id := Item.Next_Id + 1;
      Result := Make_Result (Success);
   else
      Result := Database_Failure (Status, "commit work transition and event");
   end if;
end Transition_Work;
