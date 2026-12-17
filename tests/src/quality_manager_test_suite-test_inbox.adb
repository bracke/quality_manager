with Quality_Manager.Notifications;
with Quality_Manager.Storage.Inbox.Delivery.Transports;

separate (Quality_Manager_Test_Suite)
procedure Test_Inbox (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package S renames Quality_Manager.Storage;
   package B renames S.Inbox;
   package R renames Quality_Manager.Results;
   use Quality_Manager.Notifications;
   use type B.Message;
   package D renames B.Delivery;
   Attempt, Retry : D.Ticket;
   Root : constant String := "/tmp/qm-inbox-test";
   Path : constant String := Root & "/store.db";
   DB : S.Store;
   Result : R.Operation_Result;
   Ids : B.Identifiers.Vector;
   function Make (Kind : Event_Kind; Key, Bytes : String) return B.Message is
      M : B.Message;
      Status : R.Operation_Result;
   begin
      M.Owner := To_Unbounded_String ("qm:1");
      M.Subject := To_Unbounded_String ("project:2");
      M.Occurrence := To_Unbounded_String (Key);
      M.Evidence := To_Unbounded_String (Bytes);
      Define (Kind, "qm:1", "project:2", Key, Bytes, M.Notice, Status);
      Assert (Status.Kind = R.Success, "prepare message");
      return M;
   end Make;
   First : constant B.Message := Make (Backup_Failed, "a", ASCII.NUL & ASCII.LF & String'(1 .. 700 => 'x'));
   Second : constant B.Message := Make (Approval_Required, "b", "pending");
   Value : B.Message;
   procedure Must is
   begin
      Assert (Result.Kind = R.Success, R.Message (Result));
   end Must;
begin
   if Ada.Directories.Exists (Root) then Ada.Directories.Delete_Tree (Root); end if;
   Ada.Directories.Create_Directory (Root);
   S.Open (DB, Path, True, Result);
   Must;
   B.Inspect (DB, "x", Value, Result);
   Assert (Result.Kind = R.Invalid_Request, "invalid ID");
   B.Inspect (DB, First.Notice.Id, Value, Result);
   Assert (Result.Kind = R.Not_Found and then Value.Notice.Version = 0, "missing ID");
   B.Enqueue (DB, Make (Routine_Success, "daily", "ok"), Result);
   Assert (Result.Kind = R.Invalid_Request, "routine item in inbox");
   Value := First;
   Value.Notice.Version := 2;
   B.Enqueue (DB, Value, Result);
   Assert (Result.Kind = R.Incompatible_Contract, "version");
   Value := First;
   Value.Subject := Second.Occurrence;
   B.Enqueue (DB, Value, Result);
   Assert (Result.Kind = R.Integrity_Error, "substituted subject");
   Value := First;
   Value.Evidence := Null_Unbounded_String;
   B.Enqueue (DB, Value, Result);
   Assert (Result.Kind = R.Not_Ready, "missing evidence");
   declare
      task type Writer is
         entry Done (OK : out Boolean);
      end Writer;
      task body Writer is
         Reply : R.Operation_Result;
      begin
         B.Enqueue (DB, First, Reply);
         accept Done (OK : out Boolean) do OK := Reply.Kind = R.Success; end Done;
      end Writer;
      Left, Right : Writer;
      A, C : Boolean;
   begin
      Left.Done (A);
      Right.Done (C);
      Assert (A and C, "concurrent replay");
   end;
   B.Enqueue (DB, Second, Result);
   Must;
   B.Enqueue (DB, Make (Backup_Failed, "a", "conflict"), Result);
   Assert (Result.Kind = R.Stale_Evidence, "conflicting retry");
   declare
      task type Worker is
         entry Done (Won : out Boolean);
      end Worker;
      task body Worker is
         T : D.Ticket;
         Reply : R.Operation_Result;
      begin
         D.Claim (DB, First.Notice.Id, D.Desktop, 100, T, Reply);
         accept Done (Won : out Boolean) do Won := Reply.Kind = R.Success; end Done;
      end Worker;
      Left, Right : Worker;
      A, C : Boolean;
   begin
      Left.Done (A);
      Right.Done (C);
      Assert (A xor C, "concurrent workers shared a delivery intent");
   end;
   D.Claim (DB, Second.Notice.Id, D.SMTP, 100, Attempt, Result);
   Must;
   D.Claim (DB, Second.Notice.Id, D.SMTP, 101, Retry, Result);
   Assert (Result.Kind = R.Not_Ready and then D.Number (Retry) = 0, "unresolved attempt retried");
   D.Finish (DB, Attempt, False, 101, "", Result);
   Assert (Result.Kind = R.Invalid_Request, "missing receipt");
   D.Finish (DB, Attempt, False, 101, "offline", Result);
   Must;
   D.Finish (DB, Attempt, False, 101, "offline", Result);
   Must;
   D.Finish (DB, Attempt, True, 101, "online", Result);
   Assert (Result.Kind = R.Integrity_Error, "contradictory outcome");
   S.Close (DB, Result);
   Must;
   S.Open (DB, Path, True, Result, Require_Existing => True);
   Must;
   D.Claim (DB, First.Notice.Id, D.Desktop, 1000, Retry, Result);
   Assert (Result.Kind = R.Not_Ready, "restart retried an unresolved attempt");
   D.Claim (DB, Second.Notice.Id, D.SMTP, 160, Retry, Result);
   Assert (Result.Kind = R.Not_Ready, "first retry too early");
   D.Claim (DB, Second.Notice.Id, D.SMTP, 161, Retry, Result);
   Must;
   Assert (D.Number (Retry) = 2, "restart reset retry budget");
   D.Finish (DB, Retry, False, 162, "offline", Result);
   Must;
   D.Claim (DB, Second.Notice.Id, D.SMTP, 461, Retry, Result);
   Assert (Result.Kind = R.Not_Ready, "second retry too early");
   D.Claim (DB, Second.Notice.Id, D.SMTP, 462, Retry, Result);
   Must;
   D.Finish (DB, Retry, False, 462, "offline", Result);
   Must;
   B.Enqueue (DB, Second, Result);
   Must;
   D.Claim (DB, Second.Notice.Id, D.SMTP, 1000, Retry, Result);
   Assert (Result.Kind = R.Resource_Limit and then D.Number (Retry) = 0, "fourth delivery");
   D.Claim (DB, Second.Notice.Id, D.Local_Journal, 1000, Attempt, Result);
   Must;
   D.Finish (DB, Attempt, True, 1000, "local", Result);
   Must;
   D.Claim (DB, Second.Notice.Id, D.Local_Journal, 2000, Retry, Result);
   Assert (Result.Kind = R.Not_Ready, "delivered twice");
   D.Claim (DB, First.Notice.Id, D.Local_Journal, 2000, Attempt, Result);
   Must;
   S.Close (DB, Result);
   Must;
   S.Open (DB, Path, True, Result, Require_Existing => True);
   Must;
   D.Publish_Local (DB, First, 2100, Result);
   Must;
   D.Publish_Local (DB, First, 2200, Result);
   Must;
   D.Publish_Local (DB, Make (Backup_Failed, "a", "conflict"), 2200, Result);
   Assert (Result.Kind = R.Stale_Evidence, "conflicting local replay");
   D.Publish_Local (DB, Second, 2200, Result);
   Assert (Result.Kind = R.Integrity_Error, "unrelated completion substituted for local event");
   D.Claim (DB, First.Notice.Id, D.Local_Journal, 2300, Retry, Result);
   Assert (Result.Kind = R.Not_Ready, "local journal duplicated");
   B.Pending (DB, Ids, 1, Result);
   Assert (Result.Kind = R.Resource_Limit and then Ids.Is_Empty, "partial scan");
   S.Close (DB, Result);
   Must;
   S.Open (DB, Path, False, Result, Require_Existing => True);
   Must;
   B.Pending (DB, Ids, 2, Result);
   Must;
   Assert (Natural (Ids.Length) = 2 and then Ids.Contains (First.Notice.Id)
           and then Ids.Contains (Second.Notice.Id), "pending set after restart");
   declare
      Row : S.Stored_Entity;
   begin
      S.Read (DB, "notice-local:" & First.Notice.Id, Row, Result);
      Must;
      Assert (Row.Kind = S.Event_Record and then Row.Terminal and then Row.State = "LOCAL_NOTICE_V1"
              and then Row.Payload = "cause=ERROR BACKUP_FAILED " & First.Notice.Id
                & ASCII.LF & "evidence=" & First.Notice.Evidence_Id, "redacted journal after restart");
   end;
   B.Inspect (DB, First.Notice.Id, Value, Result);
   Must;
   Assert (Value = First, "evidence changed");
   B.Inspect (DB, Second.Notice.Id, Value, Result);
   Must;
   Assert (Value = Second, "unrelated item changed");
   B.Enqueue (DB, First, Result);
   Assert (Result.Kind /= R.Success, "read-only enqueue");
   S.Close (DB, Result);
   Must;
   S.Open (DB, Path, True, Result, Require_Existing => True);
   Must;
   for Kind in Event_Kind loop
      if Actionable (Kind) then
         D.Publish_Local (DB, Make (Kind, Kind'Image, "observed"), 2500, Result);
         Must;
      end if;
   end loop;
   B.Pending (DB, Ids, 13, Result);
   Must;
   Assert (Natural (Ids.Length) = 13, "immediate notification classes");
   declare
      package T renames D.Transports;
      Options : Quality_Manager.Config.Production_Options;
      Driver : constant String := Ada.Directories.Current_Directory & "/bin/qm_adapter_fixture";
      Target : T.Route := (D.Desktop, To_Unbounded_String (Driver), To_Unbounded_String ("fixture"));
      Checks : Natural := 0;
      Allow : Natural := 0;
      function Authorized
        (Reference, Deployment, Coordinator, Occurrence, Evidence : String; Target : T.Route) return Boolean is
      begin
         Checks := Checks + 1;
         return Checks <= Allow and then Reference = "test-only" and then Deployment = "isolated"
           and then Coordinator = S.Identity (DB) and then Occurrence = Value.Notice.Id
           and then Evidence = Value.Notice.Evidence_Id and then Target.Driver = Driver;
      end Authorized;
      procedure Try (Expected : R.Result_Kind) is
      begin
         T.Dispatch (DB, Options, Value.Notice.Id, Target, Authorized'Access, Result);
         Assert (Result.Kind = Expected, "transport " & Result.Kind'Image & " " & R.Message (Result));
      end Try;
   begin
      Value := Make (Integrity_Failure, "INTEGRITY_FAILURE", "observed");
      Try (R.Authorization_Required);
      Assert (Checks = 0, "local policy attempted external authority");
      Options.Validated := True;
      Options.Transport := Quality_Manager.Config.External;
      Options.Deployment_Identity := To_Unbounded_String ("isolated");
      Options.Transport_Authority_Reference := To_Unbounded_String ("test-only");
      Try (R.Authorization_Required);
      Allow := 100;
      for Via in T.External_Channel loop
         Target.Via := Via;
         Try (R.Success);
         Try (R.Not_Ready);
      end loop;
      Value := First;
      Target.Via := D.SMTP;
      Target.Destination := To_Unbounded_String ("reject");
      Try (R.Temporarily_Unavailable);
      Try (R.Not_Ready);
      Target.Via := D.HTTPS;
      Target.Destination := To_Unbounded_String ("wrong");
      Try (R.Interrupted);
      Try (R.Not_Ready);
      Value := Second;
      Allow := Checks + 1;
      Try (R.Authorization_Required);
      B.Inspect (DB, First.Notice.Id, Value, Result);
      Must;
      Assert (Value = First, "transport failure damaged inbox");
   end;
   S.Close (DB, Result);
   Must;
   Ada.Directories.Delete_Tree (Root);
end Test_Inbox;
