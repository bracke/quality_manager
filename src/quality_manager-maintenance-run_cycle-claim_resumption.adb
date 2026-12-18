with Quality_Manager.Production;

separate (Quality_Manager.Maintenance.Run_Cycle)
procedure Claim_Resumption (Work_Key : String) is
   package S renames Quality_Manager.Storage;
   use Quality_Manager.Identities;
   Operation : constant Operation_Id := Operation_Identity ("maintenance-assessment", Work_Key);
   Journal : constant String := "journal:" & Ada.Strings.Fixed.Trim (Operation'Image, Ada.Strings.Both);
   Row : S.Stored_Entity;
   Cycle : Unbounded_String;
begin
   S.Read (Item.Database.all, Work_Key, Row, Result);
   if Result.Kind /= Success then return; end if;
   if not Pending_Assessment (Row) or else Row.State /= "AWAITING_ASSESSMENT"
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
   if Row.Kind /= S.Journal_Record or else Row.State /= "COMMITTED" then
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
