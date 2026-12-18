with Quality_Manager.Notifications;
with Quality_Manager.Storage.Inbox.Delivery;
with GNAT.SHA256;

separate (Quality_Manager.Scheduler)
procedure Apply_Health
     (Item : in out Scheduler_Type; Alerts : in out Storage.Store;
      Policy : Config.Production_Options; Value : Health.Snapshot;
      View : out Health.Report; Result : out Results.Operation_Result) is
   use Results;
   use type Health.Seconds;
   use type Health.Level;
   package N renames Quality_Manager.Notifications;
   package B renames Storage.Inbox;
   Now : constant Health.Seconds := Clock;
   Oldest : Health.Seconds := Now;
   Accepted : Boolean;
   Notice : B.Message;
   Kind : N.Event_Kind;
begin
   View := (others => <>);
   if Item.Scheduler_Id = 0 or else not Item.Bounded or else Item.Database = null then
      Result := Make_Result (Invalid_Request, "health requires a bounded scheduler");
      return;
   end if;
   Queue_State.Health_Update (Item.Scheduler_Id, 0, 0, 0, Accepted);
   if not Storage.Is_Open (Alerts) or else Storage.Identity (Alerts) = Storage.Identity (Item.Database.all) then
      Result := Make_Result (Integrity_Error, "independent incident store required");
      return;
   end if;
   View := Health.Evaluate (Policy, Storage.Identity (Item.Database.all), Now, Value);
   if View.Result.Kind = Success and then View.Mutation then
      for Check of Value.Checks loop Oldest := Health.Seconds'Min (Oldest, Check.Observed); end loop;
      Queue_State.Health_Update
        (Item.Scheduler_Id, Oldest, Oldest + Health.Seconds (Policy.Unresponsive_Seconds), 0, Accepted);
      Result := (if Accepted then Make_Result (Success)
                 else Make_Result (Stale_Evidence, "need fresh observations after health incident"));
      if not Accepted then View.Mutation := False; end if;
      return;
   end if;
   Queue_State.Health_Update (Item.Scheduler_Id, 0, 0, Now, Accepted);
   Kind := (if View.Status = Health.Unsafe or else View.Result.Kind /= Success then N.Integrity_Failure
            else N.Service_Unavailable);
   Notice.Owner := To_Unbounded_String ("supervisor:" & Storage.Identity (Alerts));
   Notice.Subject := To_Unbounded_String ("coordinator:" & Storage.Identity (Item.Database.all));
   Notice.Evidence := To_Unbounded_String ("health-v1 " & View.Status'Image & " " & View.Result.Kind'Image);
   if View.Result.Kind = Success then
      for Part in Health.Component loop
         if View.Faults (Part) then
            Append (Notice.Evidence, " " & Part'Image & "=" & To_String (Value.Checks (Part).Evidence));
         end if;
      end loop;
   else
      Append (Notice.Evidence, " " & Message (View.Result));
   end if;
   Notice.Occurrence := To_Unbounded_String (GNAT.SHA256.Digest (To_String (Notice.Evidence)));
   N.Define (Kind, To_String (Notice.Owner), To_String (Notice.Subject), To_String (Notice.Occurrence),
             To_String (Notice.Evidence), Notice.Notice, Result);
   if Result.Kind /= Success then return; end if;
   B.Delivery.Publish_Local (Alerts, Notice, Long_Long_Integer (Now), Result);
   if Result.Kind = Success then Result := View.Result; end if;
end Apply_Health;
