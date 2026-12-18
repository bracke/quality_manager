with Quality_Manager.Integrations.Quality.Operations;
with Quality_Manager.Journal;
with Quality_Manager.Production;

separate (Quality_Manager.Maintenance.Run_Cycle)
procedure Claim_Resumption (Work_Key : String) is
   package S renames Quality_Manager.Storage;
   use Quality_Manager.Identities;
   Operation : constant Operation_Id := Operation_Identity ("maintenance-assessment", Work_Key);
   Journal : constant String := "journal:" & Ada.Strings.Fixed.Trim (Operation'Image, Ada.Strings.Both);
   Row : S.Stored_Entity;
   Cycle : Unbounded_String;
   Closing : constant Boolean := Item.Failed_Run > 0;
   procedure Close_Failure is
      package Owner renames Quality_Manager.Integrations.Quality.Operations;
      package J renames Quality_Manager.Journal;
      use type Owner.Operation_State;
      Request : Quality_Manager.Verification.Assessment_Request;
      Encoded : Unbounded_String;
      Bound : Owner.Binding;
      Receipt : Owner.Snapshot;
      External : constant String := "assessment:" & Ada.Strings.Fixed.Trim (Item.Failed_Run'Image, Ada.Strings.Both);
   begin
      Quality_Manager.Verification.Read_Assessment_Request (Item.Database.all, Operation, Request, Result);
      if Result.Kind /= Success then return; end if;
      if Request.Work_Id /= Work_Key or else not Equal (Request.Project, Item.Subject)
        or else Request.Candidate_Source /= Item.Expected_Source
        or else Request.Policy_Fingerprint /= Item.Expected_Policy
        or else Request.Toolchain_Fingerprint /= Item.Expected_Toolchain
      then
         Result := Make_Result (Stale_Evidence, "terminal failure does not match signed context");
         return;
      end if;
      S.Read_Operation_Binding (Item.Database.all, Operation, S.Producer_Request, Encoded, Result);
      if Result.Kind /= Success then return; end if;
      Owner.Decode_Request (To_String (Encoded), Bound, Result);
      if Result.Kind /= Success then return; end if;
      Owner.Lookup (Item.Quality, Bound, Receipt, Result);
      if Result.Kind /= Success then return; end if;
      if Receipt.State /= Owner.Failed_State or else Receipt.Run /= Item.Failed_Run then
         Result := Make_Result (Not_Ready, "no matching terminal owner failure");
         return;
      end if;
      Renew_Coordinator_Lease (Item, Result);
      if Result.Kind /= Success then return; end if;
      S.Put (Item.Database.all,
             (Kind => S.Event_Record, Entity_Key => "event:reconcile-failure:" & Item.Supervised_Id,
              State => To_Unbounded_String ("FAILURE_CONFIRMED"), Payload => Item.Resume_Work,
              Terminal => True, Generation => 1, others => <>), Result, Insert_Only => True);
      if Result.Kind = Success and then Row.State = "INVOKING" then
         S.Advance_Operation (Item.Database.all, Operation, J.Invoking, J.Aborted, External,
                              "producer confirmed terminal failure", Result);
      end if;
      if Result.Kind = Success then
         Transition (Item.Database.all, Work_Key, Quality_Manager.Model.Executing, Quality_Manager.Model.Failed,
                     "producer-failed", "producer confirmed terminal failure", External, Result);
      end if;
      if Result.Kind = Success then Item.Supervised_Id := Cycle; end if;
   end Close_Failure;
begin
   S.Read (Item.Database.all, Work_Key, Row, Result);
   if Result.Kind /= Success then return; end if;
   if not Pending_Assessment (Row) or else Row.State /= (if Closing then "EXECUTING" else "AWAITING_ASSESSMENT")
     or else Row.Generation /= Item.Resume_Generation or else Item.Resume_Work /= Work_Key
   then
      Result := Make_Result (Stale_Evidence, "measured assessment generation changed");
      return;
   end if;
   declare
      Link : constant String := JSON_String (To_String (Row.Payload), "global_remediation");
      Prefix : constant String := "assessment:";
   begin
      if Link'Length /= Prefix'Length + 64
        or else Ada.Strings.Fixed.Index (Link, Prefix) /= Link'First then
         Result := Make_Result (Integrity_Error, "invalid measured assessment link");
         return;
      end if;
      Cycle := To_Unbounded_String (Link (Link'First + Prefix'Length .. Link'Last));
   end;
   if not Quality_Manager.Production.Hex (To_String (Cycle))
     or else Work_Key /= Canonical_Digest ([Text_Value ("maintenance-assessment"), Text_Value (To_String (Cycle))])
   then
      Result := Make_Result (Integrity_Error, "measured cycle identity changed");
      return;
   end if;
   S.Read (Item.Database.all, "cycle:" & To_String (Cycle), Row, Result);
   if Result.Kind /= Success then return; end if;
   if Row.Kind /= S.Cycle_Record or else Row.Terminal or else Row.State /= "QUEUED" then
      Result := Make_Result (Not_Ready, "original cycle is no longer queued");
      return;
   end if;
   S.Read (Item.Database.all, Journal, Row, Result);
   if Result.Kind /= Success then return; end if;
   if Closing then
      if Row.Kind /= S.Journal_Record or else To_String (Row.State) not in "INVOKING" | "ABORTED" then
         Result := Make_Result (Not_Ready, "failure reconciliation requires the original invocation");
      else
         Close_Failure;
      end if;
      return;
   elsif Row.Kind /= S.Journal_Record or else Row.State /= "COMMITTED" then
      Result := Make_Result (Not_Ready, "planning requires a committed assessment");
      return;
   end if;
   --  Consume the fresh grant once even if Improve fails again. Keep the original cycle and producer identity.
   S.Put (Item.Database.all,
          (Kind => S.Event_Record, Entity_Key => "event:resume-planning:" & Item.Supervised_Id,
           State => To_Unbounded_String ("PLANNING_RESUMED"), Payload => Item.Resume_Work,
           Terminal => True, Generation => 1, others => <>), Result, Insert_Only => True);
   if Result.Kind = Success then Item.Supervised_Id := Cycle; end if;
end Claim_Resumption;
