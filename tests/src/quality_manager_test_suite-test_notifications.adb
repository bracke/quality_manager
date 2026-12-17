with Quality_Manager.Notifications;

separate (Quality_Manager_Test_Suite)
procedure Test_Notifications (Item : in out Fixture) is
   pragma Unreferenced (Item);
   use Quality_Manager.Notifications;
   package R renames Quality_Manager.Results;
   Owner : constant String := "qm:1";
   Subject : constant String := "project:2";
   Event : constant String := "event:3";
   Proof : constant String := "pending";
   Value, Saved : Notification;
   Result : R.Operation_Result;

   function Replay (Input : Notification) return R.Result_Kind is
     (Verify (Input, Approval_Required, Owner, Subject, Event, Proof).Kind);

   procedure Refuse (A, B, C, Data : String; Reason : R.Result_Kind) is
   begin
      Value := Saved;
      Define (Approval_Required, A, B, C, Data, Value, Result);
      Assert (Result.Kind = Reason and then Value.Version = 0, "invalid observation issued a notification");
      Assert (Verify (Saved, Approval_Required, A, B, C, Data).Kind = Reason, "invalid replay accepted");
   end Refuse;
begin
   for Kind in Event_Kind loop
      Define (Kind, Owner, Subject, Event, Proof, Value, Result);
      Assert (Result.Kind = R.Success and then Actionable (Kind) = (Kind /= Routine_Success), "wrong routing");
      Assert (Value.Priority = (case Kind is
                 when Routine_Success => Informational,
                 when Approval_Required | Capacity_Deferred => Warning,
                 when Assessment_Failed | Regression_Detected | Backup_Failed => Error,
                 when Service_Unavailable | Integrity_Failure | Critical_Security | Authorization_Violation
                   | Unsafe_Integration | Attempts_Exhausted => Critical), "wrong severity");
      Assert (Verify (Value, Kind, Owner, Subject, Event, Proof).Kind = R.Success, "exact replay refused");
   end loop;
   Define (Approval_Required, Owner, Subject, Event, Proof, Saved, Result);
   Assert (Saved.Id = "80f2f63d4f6c83e0a2faf7e83f5ebc649a3849d68b6d3545bc9f2702ede1dea5", "v1 identity changed");
   Define (Approval_Required, Owner, Subject, Event, "changed", Value, Result);
   Assert (Saved.Id = Value.Id and then Replay (Value) = R.Stale_Evidence, "conflict hidden by new identity");
   Assert (Verify (Saved, Approval_Required, Owner & "p", "roject:2", Event, Proof).Kind = R.Integrity_Error,
           "key framing lost");
   Assert (Verify (Saved, Approval_Required, Owner, Subject, "event:4", Proof).Kind = R.Integrity_Error,
           "wrong occurrence");
   Assert (Verify (Saved, Capacity_Deferred, Owner, Subject, Event, Proof).Kind = R.Integrity_Error, "wrong kind");
   Value := Saved;
   Value.Priority := Critical;
   Assert (Replay (Value) = R.Integrity_Error, "forged severity");
   Value := Saved;
   Value.Version := 2;
   Assert (Replay (Value) = R.Incompatible_Contract, "future schema");
   Refuse ("", Subject, Event, Proof, R.Invalid_Request);
   Refuse (Owner, "a b", Event, Proof, R.Invalid_Request);
   Refuse (Owner, Subject, Event & ASCII.LF, Proof, R.Invalid_Request);
   Refuse (Owner, Subject, [1 .. Maximum_Key_Length + 1 => 'x'], Proof, R.Invalid_Request);
   Refuse (Owner, Subject, Event, "", R.Not_Ready);
   Refuse (Owner, Subject, Event, " " & ASCII.HT, R.Not_Ready);
   Refuse (Owner, Subject, Event, [1 .. Maximum_Evidence_Length + 1 => 'x'], R.Resource_Limit);
   Define (Backup_Failed, [1 .. Maximum_Key_Length => 'x'], Subject, Event,
           [1 .. Maximum_Evidence_Length => 'y'], Value, Result);
   Assert (Result.Kind = R.Success and then Replay (Saved) = R.Success, "boundary or unrelated state changed");
end Test_Notifications;
