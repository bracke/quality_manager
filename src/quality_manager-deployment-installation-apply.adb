separate (Quality_Manager.Deployment.Installation)
procedure Apply
  (Value : Plan; Authorization_Path : String; Now : Interfaces.Unsigned_64;
   Result : out Operation_Result;
   Cancelled : Quality_Manager.Integrations.Processes.Cancellation_Check := null) is
   use type Ada.Calendar.Time;
   use type S.Record_Kind;
   use type Quality_Manager.Journal.Journal_State;
   use type Quality_Manager.Integrations.Processes.Cancellation_Check;
   Doc, Policy, Authority : D.Document;
   Store : S.Store;
   Closed : Operation_Result;
   Generation : Interfaces.Unsigned_64 := 0;
   Lease_Held : Boolean := False;
   Lease_Until : Interfaces.Unsigned_64 := 0;
   Started : constant Ada.Calendar.Time := Ada.Calendar.Clock;
   Expires : Interfaces.Unsigned_64;
   Owner : constant String := Ada.Characters.Conversions.To_String
     (Database.UUIDs.UUID_To_String (Database.UUIDs.Generate_UUID));
   Resource : Unbounded_String;
   Operation : Quality_Manager.Identities.Operation_Id;
   State : Quality_Manager.Journal.Journal_State;
   Request : Unbounded_String;
   Stored : S.Stored_Entity;
   Interrupted_Application : exception;
   File_Conflict : exception;

   function Clock return Interfaces.Unsigned_64 is
      Elapsed : constant Duration := Ada.Calendar.Clock - Started;
   begin
      Require (Elapsed >= 0.0 and then Elapsed <= 3_600.0
               and then Now <= Interfaces.Unsigned_64'Last - 3_600);
      return Now + Interfaces.Unsigned_64 (Long_Long_Integer (Long_Long_Float'Floor (Long_Long_Float (Elapsed))));
   end Clock;

   procedure Fence is
      Current : constant Interfaces.Unsigned_64 := Clock;
   begin
      if Cancelled /= null and then Cancelled.all then raise Interrupted_Application; end if;
      if Current >= Expires then raise Interrupted_Application; end if;
      Require (File_Digest (Text (Doc, "policy_path")) = Text (Doc, "policy_sha256")
               and then File_Digest (Text (Policy, "operator_public_key")) =
                 Text (Policy, "operator_public_key_sha256"));
      if Current >= Lease_Until then raise Interrupted_Application; end if;
      if Lease_Until - Current <= 20 then
         Lease_Until := Interfaces.Unsigned_64'Min (Expires, Current + 60);
         S.Renew_Exclusive_Lease
           (Store, To_String (Resource), Owner, Generation, Current, Lease_Until, Result);
         if Result.Kind /= Success then raise Interrupted_Application; end if;
      end if;
   end Fence;

   procedure Finish is
   begin
      if Lease_Held then S.Release_Lease (Store, To_String (Resource), Owner, Generation, Closed); end if;
      S.Close (Store, Closed);
   end Finish;

   procedure Inspect_Current_Environment is
      Settings : Quality_Manager.Config.Settings;
      Observed : Observation;
   begin
      Quality_Manager.Config.Load_Production
        (Text (Doc, "config_path"), Text (Doc, "deployment_identity"), Settings, Result);
      Require (Result.Kind = Success);
      Quality_Manager.Deployment.Evidence.Inspect (Settings, Text (Doc, "evidence_path"), Observed, Result);
      Require (Result.Kind = Success and then Accepted (Observed));
   end Inspect_Current_Environment;

   procedure Authorize is
      Before : Unbounded_String;
   begin
      Read (Authorization_Path, Authority);
      Header (Authority, "deployment-installation-authorization", 8);
      Require (Text (Authority, "purpose") = "install-only"
               and then Text (Authority, "deployment_identity") = Text (Doc, "deployment_identity")
               and then Hash_Field (Authority, "plan_sha256") = Fingerprint (Value)
               and then Hash_Field (Authority, "policy_sha256") = Text (Doc, "policy_sha256"));
      Expires := Number (Authority, "expires_at");
      Require (Number (Authority, "issued_at") <= Now and then Now < Expires
               and then Expires - Number (Authority, "issued_at") <= Number (Policy, "maximum_grant_seconds"));
      Before := To_Unbounded_String (File_Digest (Authorization_Path));
      Quality_Manager.Release_Artifacts.Verify
        (Authorization_Path, Text (Policy, "operator_public_key"), Result);
      Require (Result.Kind = Success and then File_Digest (Authorization_Path) = To_String (Before)
               and then File_Digest (Text (Policy, "operator_public_key")) =
                 Text (Policy, "operator_public_key_sha256"));
   end Authorize;

   function Exact (Path, SHA256 : String; Mode : Natural) return Boolean is
      Status : constant M.Entry_Status := M.Entry_Status_Of (Path);
      Current : M.Account_Id;
   begin
      if Hostkit.FS.Kind_Of (Path) /= Hostkit.FS.Ordinary_File_Entry or else Hostkit.FS.Is_Link (Path)
        or else not Status.Available or else Status.Mode mod 8#10000# /= Mode
        or else not Hostkit.Process.Current_User_Account (Current) or else Status.User_Id /= Current
      then return False; end if;
      return File_Digest (Path) = SHA256;
   end Exact;

   procedure Check_Target (Path, SHA256 : String; Mode : Natural; Must_Exist : Boolean := False) is
   begin
      if Hostkit.FS.Kind_Of (Path) = Hostkit.FS.Missing_Entry and then not Hostkit.FS.Is_Link (Path) then
         if Must_Exist then raise File_Conflict; end if;
      elsif not Exact (Path, SHA256, Mode) then raise File_Conflict;
      end if;
   end Check_Target;

   procedure Directory (Path : String; Create : Boolean) is
      Status : M.Entry_Status;
      Current : M.Account_Id;
   begin
      if Hostkit.FS.Kind_Of (Path) = Hostkit.FS.Missing_Entry and then not Hostkit.FS.Is_Link (Path) then
         if not Create then return; end if;
         Fence;
         Require (Hostkit.Private_Paths.Create_Directory (Path) = Hostkit.Private_Paths.Created);
         Require (Hostkit.Durability.Sync_Directory (Ada.Directories.Containing_Directory (Path)) =
                    Hostkit.Durability.Synced);
      end if;
      Existing_Path (Path, True);
      Status := M.Entry_Status_Of (Path);
      Require (Status.Available and then Hostkit.Process.Current_User_Account (Current)
               and then Status.User_Id = Current and then Status.Mode / 16 mod 2 = 0
               and then Status.Mode / 2 mod 2 = 0);
   end Directory;

   procedure Targets (Create : Boolean; Must_Exist : Boolean := False) is
      Path : constant String := Text (Doc, "bundle_path");
   begin
      Directory (Text (Doc, "root") & "/releases", Create);
      Directory (Path, Create);
      Directory (Path & "/bin", Create);
      Directory (Path & "/config", Create);
      Directory (Path & "/systemd", Create);
      Check_Target (Path & "/bin/quality-manager", Text (Doc, "coordinator_sha256"), 8#700#, Must_Exist);
      Check_Target (Path & "/bin/qm_improve_state_identity", Text (Doc, "identity_helper_sha256"),
                    8#700#, Must_Exist);
      Check_Target (Path & "/config/production.json", Text (Doc, "config_sha256"), 8#600#, Must_Exist);
      Check_Target (Path & "/systemd/quality-manager.service", GNAT.SHA256.Digest (Service_Unit (Doc)),
                    8#600#, Must_Exist);
      if Text (Doc, "mode") in "timer" | "user-timer" then
         Check_Target (Path & "/systemd/quality-manager.timer", GNAT.SHA256.Digest (Timer_Unit), 8#600#, Must_Exist);
      end if;
   end Targets;

   procedure Publish (Source, Content, Target, SHA256 : String; Mode : Natural) is
      Temporary : constant String := Target & ".pending-" & Owner;
      Input, Output : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Buffer : String (1 .. 65_536);
      Count : Integer;
      Total : Long_Long_Integer := 0;
      Parent : constant String := Ada.Directories.Containing_Directory (Target);
      Parent_Identity : constant M.Entry_Identity := M.Entry_Identity_Of (Parent);
      Supported : Boolean;
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
      Removed : Boolean;
      pragma Unreferenced (Removed);
   begin
      Fence;
      Check_Target (Target, SHA256, Mode);
      if Exact (Target, SHA256, Mode) then
         Require (Hostkit.Durability.Sync_File (Target) = Hostkit.Durability.Synced
                  and then Hostkit.Durability.Sync_Directory (Parent) = Hostkit.Durability.Synced);
         return;
      end if;
      Existing_Path (Parent, True);
      Require (Parent_Identity.Available);
      Output := Hostkit.Regular_Files.Create_New (Temporary, Mode);
      Require (Output /= GNAT.OS_Lib.Invalid_FD);
      if Source'Length > 0 then
         Input := Hostkit.Regular_Files.Open_Read (Source, False, Supported);
         Require (Supported and then Input /= GNAT.OS_Lib.Invalid_FD);
         loop
            Fence;
            Count := GNAT.OS_Lib.Read (Input, Buffer'Address, Buffer'Length);
            Require (Count >= 0);
            exit when Count = 0;
            Total := Total + Long_Long_Integer (Count);
            Require (Total <= 1_073_741_824);
            Require (GNAT.OS_Lib.Write (Output, Buffer'Address, Count) = Count);
            GNAT.SHA256.Update (Hash, Buffer (1 .. Count));
         end loop;
         GNAT.OS_Lib.Close (Input);
         Input := GNAT.OS_Lib.Invalid_FD;
      else
         Require (GNAT.OS_Lib.Write (Output, Content'Address, Content'Length) = Content'Length);
         GNAT.SHA256.Update (Hash, Content);
      end if;
      Require (GNAT.SHA256.Digest (Hash) = SHA256
               and then Hostkit.Durability.Sync_Descriptor (Integer (Output)) = Hostkit.Durability.Synced);
      GNAT.OS_Lib.Close (Output);
      Output := GNAT.OS_Lib.Invalid_FD;
      Require (Exact (Temporary, SHA256, Mode));
      Fence;
      Existing_Path (Parent, True);
      Require (M.Entry_Identity_Of (Parent) = Parent_Identity);
      if not Hostkit.FS.Move_No_Replace (Temporary, Target) then
         if not Exact (Target, SHA256, Mode) then raise File_Conflict; end if;
         Removed := Hostkit.FS.Delete_File (Temporary);
      end if;
      Fence;
      Require (Hostkit.Durability.Sync_Directory (Parent) = Hostkit.Durability.Synced);
   exception
      when others =>  --  AQ: audited exception boundary
         if Input /= GNAT.OS_Lib.Invalid_FD then GNAT.OS_Lib.Close (Input); end if;
         if Output /= GNAT.OS_Lib.Invalid_FD then GNAT.OS_Lib.Close (Output); end if;
         if Hostkit.FS.Kind_Of (Temporary) = Hostkit.FS.Ordinary_File_Entry then
            Removed := Hostkit.FS.Delete_File (Temporary);
         end if;
         raise;
   end Publish;

   procedure Journal_Intent is
      Key : constant String := "journal:" & Ada.Strings.Fixed.Trim (Operation'Image, Ada.Strings.Both);
   begin
      S.Read (Store, Key, Stored, Result);
      if Result.Kind = Not_Found then
         S.Prepare_Operation (Store, Operation, "deployment-installation", Fingerprint (Value),
                              Text (Doc, "bundle_path"), Result, Request_Binding => Encode (Value));
         Require (Result.Kind = Success);
         State := Quality_Manager.Journal.Prepared;
      else
         Require (Result.Kind = Success and then Stored.Kind = S.Journal_Record);
         S.Read_Operation_Binding (Store, Operation, S.Producer_Request, Request, Result);
         Require (Result.Kind = Success and then To_String (Request) = Encode (Value));
         State := Quality_Manager.Journal.Journal_State'Value (To_String (Stored.State));
         Require (State not in Quality_Manager.Journal.Aborted | Quality_Manager.Journal.Needs_Intervention);
      end if;
   end Journal_Intent;

   procedure Advance (Next : Quality_Manager.Journal.Journal_State) is
   begin
      Fence;
      S.Advance_Operation (Store, Operation, State, Next, Text (Doc, "bundle_path"), "", Result);
      Require (Result.Kind = Success);
      State := Next;
   end Advance;

   procedure Install is
      Path : constant String := Text (Doc, "bundle_path");
   begin
      Targets (True);
      Publish (Text (Doc, "coordinator_source"), "", Path & "/bin/quality-manager",
               Text (Doc, "coordinator_sha256"), 8#700#);
      Publish (Text (Doc, "identity_helper_source"), "", Path & "/bin/qm_improve_state_identity",
               Text (Doc, "identity_helper_sha256"), 8#700#);
      Publish (Text (Doc, "config_path"), "", Path & "/config/production.json", Text (Doc, "config_sha256"), 8#600#);
      Publish ("", Service_Unit (Doc), Path & "/systemd/quality-manager.service",
               GNAT.SHA256.Digest (Service_Unit (Doc)), 8#600#);
      if Text (Doc, "mode") in "timer" | "user-timer" then
         Publish ("", Timer_Unit, Path & "/systemd/quality-manager.timer", GNAT.SHA256.Digest (Timer_Unit), 8#600#);
      end if;
      Targets (False, True);
   end Install;
begin
   Result := Make_Result
     (Authorization_Required, "complete plan and independent signed installation authority required",
                          "qm.deployment.authorization");
   Require (Ready (Value) and then GNAT.SHA256.Digest (Encode (Value)) = Fingerprint (Value));
   Parse (Encode (Value), Doc);
   Validate_Policy (Text (Doc, "policy_path"), Policy);
   Validate_Plan (Doc, Policy, Text (Doc, "policy_path"));
   Require (Text (Doc, "bundle_sha256") = Bundle_Digest (Doc));
   Authorize;
   Inspect_Current_Environment;
   Targets (False);
   S.Open (Store, Text (Doc, "coordinator_database"), True, Result, Require_Existing => True);
   if Result.Kind /= Success then return; end if;
   Require (S.Identity (Store) = Text (Doc, "coordinator_identity"));
   Resource := To_Unbounded_String ("deployment-installation:" & GNAT.SHA256.Digest (Text (Doc, "root")));
   Operation := Quality_Manager.Identities.Operation_Identity ("deployment-installation", Fingerprint (Value));
   Lease_Until := Interfaces.Unsigned_64'Min (Expires, Clock + 60);
   S.Acquire_Exclusive_Lease
     (Store, To_String (Resource), Owner, Clock, Lease_Until, Generation, Result);
   if Result.Kind /= Success then Finish; return; end if;
   Lease_Held := True;
   Validate_Plan (Doc, Policy, Text (Doc, "policy_path"));
   Journal_Intent;
   if State = Quality_Manager.Journal.Committed then
      Targets (False, True);
   else
      if State = Quality_Manager.Journal.Prepared then Advance (Quality_Manager.Journal.Invoking); end if;
      Install;
      Validate_Plan (Doc, Policy, Text (Doc, "policy_path"));
      if State = Quality_Manager.Journal.Invoking then Advance (Quality_Manager.Journal.Reconciling); end if;
      Advance (Quality_Manager.Journal.Committed);
   end if;
   Result := Make_Result (Success, "exact installation bundle committed; activation remains separately authorized");
   Finish;
exception
   when Interrupted_Application =>
      Finish;
      Result := Make_Result (Interrupted, "installation interrupted; exact durable intent retained for recovery",
                             "qm.deployment.interrupted");
   when File_Conflict =>
      Finish;
      Result := Make_Result (Integrity_Error, "installation target differs; existing content preserved",
                             "qm.deployment.conflict");
   when Error : Invalid_Input | Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error
      | Ada.IO_Exceptions.Data_Error | Constraint_Error =>
      Finish;
      Result := Make_Result (Authorization_Required, "missing, changed or unsupported installation authority or input: "

                             & Ada.Exceptions.Exception_Message (Error),
                             "qm.deployment.authorization");
end Apply;
