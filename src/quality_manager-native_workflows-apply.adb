separate (Quality_Manager.Native_Workflows)
procedure Apply
  (Value : Plan; Authorization_Path : String; Now : Interfaces.Unsigned_64;
   Result : out Operation_Result; Cancelled : P.Cancellation_Check := null) is
   use type Ada.Calendar.Time;
   use type P.Cancellation_Check;
   use type S.Record_Kind;
   use type Quality_Manager.Journal.Journal_State;
   Doc, Policy, Request, Native, Observed, Authority, Reply : D.Document;
   Store : S.Store;
   Closed : Operation_Result;
   Expires, Lease_Until : Interfaces.Unsigned_64 := 0;
   Generation : Interfaces.Unsigned_64 := 0;
   Lease_Held : Boolean := False;
   Started : constant Ada.Calendar.Time := Ada.Calendar.Clock;
   Owner : constant String := Ada.Characters.Conversions.To_String
     (Database.UUIDs.UUID_To_String (Database.UUIDs.Generate_UUID));
   Resource : Unbounded_String;
   Operation : Quality_Manager.Identities.Operation_Id;
   State : Quality_Manager.Journal.Journal_State;
   Stored : S.Stored_Entity;
   Binding : Unbounded_String;
   Stage : Unbounded_String := To_Unbounded_String ("validate intent");
   Interrupted_Application : exception;

   function Clock return Interfaces.Unsigned_64 is
      Elapsed : constant Duration := Ada.Calendar.Clock - Started;
   begin
      Require (Elapsed >= 0.0 and then Elapsed <= 3_600.0
               and then Now <= Interfaces.Unsigned_64'Last - 3_600);
      return Now + Interfaces.Unsigned_64 (Long_Long_Integer (Long_Long_Float'Floor (Long_Long_Float (Elapsed))));
   end Clock;

   procedure Finish is
   begin
      if Lease_Held then S.Release_Lease (Store, To_String (Resource), Owner, Generation, Closed); end if;
      S.Close (Store, Closed);
   end Finish;

   procedure Fence is
      Current : constant Interfaces.Unsigned_64 := Clock;
   begin
      if (Cancelled /= null and then Cancelled.all) or else Current >= Expires or else Current >= Lease_Until then
         raise Interrupted_Application;
      end if;
      Require (File_Digest (Text (Doc, "policy_path")) = Text (Doc, "policy_sha256")
               and then File_Digest (Text (Policy, "operator_public_key")) =
                 Text (Policy, "operator_public_key_sha256"));
      Lease_Until := Interfaces.Unsigned_64'Min (Expires, Current + 60);
      S.Renew_Exclusive_Lease (Store, To_String (Resource), Owner, Generation, Current, Lease_Until, Result);
      if Result.Kind /= Success then raise Interrupted_Application; end if;
   end Fence;

   function Cancel_Process return Boolean is
   begin
      Fence;
      return False;
   exception
      when Interrupted_Application | Invalid_Input => return True;
   end Cancel_Process;

   procedure Authorize is
      Before : Unbounded_String;
   begin
      Read (Authorization_Path, Authority);
      Header (Authority, "native-workflow-authorization", 7);
      Require (Text (Authority, "purpose") = "initialize-only"
               and then Text (Authority, "plan_sha256") = Fingerprint (Value)
               and then Text (Authority, "policy_sha256") = Text (Doc, "policy_sha256"));
      Expires := Number (Authority, "expires_at");
      Require (Number (Authority, "issued_at") <= Now and then Now < Expires
               and then Expires - Number (Authority, "issued_at") <= Number (Policy, "maximum_grant_seconds"));
      Before := To_Unbounded_String (File_Digest (Authorization_Path));
      Quality_Manager.Release_Artifacts.Verify (Authorization_Path, Text (Policy, "operator_public_key"), Result);
      Require (Result.Kind = Success and then File_Digest (Authorization_Path) = To_String (Before)
               and then File_Digest (Text (Policy, "operator_public_key")) =
                 Text (Policy, "operator_public_key_sha256"));
   end Authorize;

   procedure Journal_Intent is
      Key : constant String := "journal:" & Ada.Strings.Fixed.Trim (Operation'Image, Ada.Strings.Both);
   begin
      S.Read (Store, Key, Stored, Result);
      if Result.Kind = Not_Found then
         S.Prepare_Operation (Store, Operation, "native-workflow-initialization", Fingerprint (Value),
                              Text (Policy, "project_path"), Result, Request_Binding => Encode (Value));
         Require (Result.Kind = Success);
         State := Quality_Manager.Journal.Prepared;
      else
         Require (Result.Kind = Success and then Stored.Kind = S.Journal_Record);
         S.Read_Operation_Binding (Store, Operation, S.Producer_Request, Binding, Result);
         Require (Result.Kind = Success and then To_String (Binding) = Encode (Value));
         State := Quality_Manager.Journal.Journal_State'Value (To_String (Stored.State));
         Require (State not in Quality_Manager.Journal.Aborted | Quality_Manager.Journal.Needs_Intervention);
      end if;
   end Journal_Intent;

   procedure Advance (Next : Quality_Manager.Journal.Journal_State) is
   begin
      Fence;
      S.Advance_Operation (Store, Operation, State, Next, Text (Policy, "project_path"), "", Result);
      Require (Result.Kind = Success);
      State := Next;
   end Advance;

   procedure Reconcile_Owner is
   begin
      if State = Quality_Manager.Journal.Prepared then Advance (Quality_Manager.Journal.Invoking); end if;
      Text (Native, "action", "inspect");
      Text (Native, "expected_state", "unknown");
      Stage := To_Unbounded_String ("inspect owner");
      Invoke (Policy, Native, Reply, Cancel_Process'Unrestricted_Access);
      if Text (Reply, "state") = "missing" then
         Require (State = Quality_Manager.Journal.Invoking);
         Text (Native, "action", "initialize");
         Text (Native, "expected_state", "missing");
         Text (Native, "expected_plan_sha256", Text (Observed, "plan_sha256"));
         Native.Set_Member (Native.Root, "allow_create", Native.New_Boolean (True));
         Fence;
         Stage := To_Unbounded_String ("initialize owner");
         Invoke (Policy, Native, Reply, Cancel_Process'Unrestricted_Access);
         Require (Text (Reply, "state") in "initialized" | "adopted");
      else
         Require (Text (Reply, "state") = "existing");
      end if;
      Fence;
      Stage := To_Unbounded_String ("reconcile owner");
      Require (Text (Reply, "project_identity")'Length > 0
               and then Text (Reply, "initialization_operation") = Text (Native, "operation_binding")
               and then Text (Reply, "initialization_plan") = Text (Observed, "plan_sha256")
               and then Text (Reply, "configuration_fingerprint") = Text (Observed, "configuration_fingerprint"));
      if State = Quality_Manager.Journal.Invoking then Advance (Quality_Manager.Journal.Reconciling); end if;
      if State = Quality_Manager.Journal.Reconciling then Advance (Quality_Manager.Journal.Committed); end if;
   end Reconcile_Owner;

begin
   Result := Make_Result
     (Authorization_Required, "complete native intent and independent initialize-only grant required");
   Require (Ready (Value) and then GNAT.SHA256.Digest (Encode (Value)) = Fingerprint (Value));
   Parse (Encode (Value), Doc);
   Decode (Doc, Text (Doc, "policy_path"), Policy, Request, Native, Observed);
   if Text (Observed, "state") = "existing" then
      Invoke (Policy, Native, Reply, Cancelled);
      Require (Text (Reply, "state") = "existing"
               and then Text (Reply, "project_identity") = Text (Observed, "project_identity")
               and then Text (Reply, "configuration_fingerprint") = Text (Observed, "configuration_fingerprint"));
      Result := Make_Result (Success, "existing native workflow preserved through read-only inspection");
      return;
   end if;
   Stage := To_Unbounded_String ("authorize");
   Authorize;
   if Cancelled /= null and then Cancelled.all then raise Interrupted_Application; end if;
   Stage := To_Unbounded_String ("open coordinator");
   S.Open (Store, Text (Policy, "coordinator_database"), True, Result, Require_Existing => True);
   Require (Result.Kind = Success and then S.Identity (Store) = Text (Policy, "coordinator_identity"));
   Resource := To_Unbounded_String ("native-workflow:" & GNAT.SHA256.Digest (Text (Policy, "project_path")));
   Operation := Quality_Manager.Identities.Operation_Identity ("native-workflow", Fingerprint (Value));
   Lease_Until := Interfaces.Unsigned_64'Min (Expires, Clock + 60);
   Stage := To_Unbounded_String ("acquire lease");
   S.Acquire_Exclusive_Lease (Store, To_String (Resource), Owner, Clock, Lease_Until, Generation, Result);
   if Result.Kind /= Success then Finish; return; end if;
   Lease_Held := True;
   Fence;
   Stage := To_Unbounded_String ("persist intent");
   Journal_Intent;
   Reconcile_Owner;
   Result := Make_Result (Success, "exact native initialization committed; existing work and source preserved");
   Finish;
exception
   when Interrupted_Application | Invocation_Interrupted =>
      Finish;
      Result := Make_Result (Interrupted, "native initialization interrupted; exact durable intent retained");
   when Error : Invalid_Input | Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error
      | Ada.IO_Exceptions.Data_Error | Constraint_Error =>
      Finish;
      Result := Make_Result (Authorization_Required, "native initialization refused at " & To_String (Stage)
                             & ": " & Message (Result) & " " & Ada.Exceptions.Exception_Message (Error));
end Apply;
