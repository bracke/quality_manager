separate (Quality_Manager_Test_Suite.Test_Integration_Authority.Test_Qualified_Dispatch.Test_Qualified_Recovery)
procedure Check_Dispatch is
   use type Native.Restoration_State;
   Directory : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-recovery-dispatch-test-");
   Original_Path : constant String := S.Location (Local_Store);
   Fixture_Program : constant String := Ada.Directories.Full_Name ("bin/qm_recovery_native_fixture");
   Authorization_Id : Unbounded_String;

   function Outcome_JSON (State : String) return String is
      Payload : Unbounded_String := To_Unbounded_String
        ("{""schema_version"":1,""kind"":""qualified-recovery-outcome-v1""");
      procedure Put (Name, Raw : String) is
      begin
         Append (Payload, ",""" & Name & """:""" & Jsonlib.Serializers.Escape (Raw) & '"');
      end Put;
   begin
      for Field in RC.Binding_Field loop
         if Field in RC.Recovery_Operation | RC.Integration_Operation | RC.Execution_Operation | RC.Preimage_SHA256
           | RC.Integration_Outcome_SHA256 | RC.Integrated_Source | RC.Failure_Id | RC.Failure_SHA256
           | RC.Coordinator_Policy | RC.Lease_Resource | RC.Lease_Owner | RC.Fence
         then Put (RC.Field_Name (Field), To_String (Recovery_Context.Native (Field))); end if;
      end loop;
      Put ("candidate_id", To_String (Context.Native (C.Candidate)));
      Put ("project_identity", To_String (Recovery_Context.Native (RC.Project)));
      Put ("task_id", To_String (Recovery_Context.Native (RC.Task_Id)));
      Put ("execution_generation", To_String (Recovery_Context.Native (RC.Generation)));
      Put ("workspace_id", To_String (Recovery_Context.Native (RC.Workspace)));
      Put ("invocation_id", To_String (Recovery_Context.Native (RC.Invocation)));
      Put ("authorization_id", To_String (Authorization_Id));
      Put ("resulting_source", To_String (Context.Native (C.Baseline)));
      Put ("restoration_state", State);
      Put ("native_preparation_state", "failed");
      Put ("remediation_verification_state", "failed");
      return To_String (Payload) & '}';
   end Outcome_JSON;

   procedure Exercise (Case_Number : Positive) is
      Working : constant String := Directory & '/' & Ada.Strings.Fixed.Trim (Case_Number'Image, Ada.Strings.Both);
      Database : aliased S.Store;
      Runner, Offline : Native.Adapter;
      Outcome : Native.Recovery_Outcome;
      Retained, Historical, Historical_Id : Unbounded_String;
      Row : S.Stored_Entity;
      Code : Integer;
      Changed : Recovery_Contexts.Context := Recovery_Context;
      Negative : constant Boolean := Case_Number in 3 | 4;
      State : constant String :=
        (if Case_Number = 3 then "aborted" elsif Case_Number = 4 then "intervention_required" else "restored");

      procedure Write (Name, Raw : String) is
         File : Ada.Text_IO.File_Type;
      begin
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Working & '/' & Name);
         Ada.Text_IO.Put (File, Raw);
         Ada.Text_IO.Close (File);
      end Write;

      function Read (Name : String) return String is
         File : Ada.Text_IO.File_Type;
         Value : Unbounded_String;
      begin
         Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Working & '/' & Name);
         while not Ada.Text_IO.End_Of_File (File) loop Append (Value, Ada.Text_IO.Get_Line (File)); end loop;
         Ada.Text_IO.Close (File);
         return To_String (Value);
      end Read;

      function Reentrant_Fence return Boolean is
      begin
         S.Read (Database, To_String (Recovery_Context.Work_Id), Row, Result);
         return Result.Kind = Success;
      end Reentrant_Fence;

      procedure Check_Maintenance is
         Scheduler : aliased Quality_Manager.Scheduler.Scheduler_Type;
         Item : Quality_Manager.Maintenance.Context;
         Quality : Quality_Manager.Integrations.Quality.Adapter;
         Planner : Quality_Manager.Integrations.Improve.Adapter;
      begin
         Quality_Manager.Scheduler.Initialize (Scheduler);
         Quality_Manager.Scheduler.Configure (Scheduler, Database'Unchecked_Access, 1, 1);
         Quality_Manager.Integrations.Quality.Initialize (Quality, "/bin/false", "not-used-quality.database");
         Quality_Manager.Integrations.Improve.Initialize
           (Planner, "/bin/false", "not-used-config.toml", "not-used-quality.database", "not-used-improve.database");
         Quality_Manager.Maintenance.Initialize
           (Item, Database'Unchecked_Access, Scheduler'Unchecked_Access, Quality, Planner, Offline);
         Quality_Manager.Maintenance.Reconcile_Authorized_Work (Item, "", Now + 1_000, Result);
         Quality_Manager.Scheduler.Shutdown (Scheduler);
         Check ("maintenance consumes historical recovery without invoking unavailable upstream programs");
      end Check_Maintenance;
   begin
      Ada.Directories.Create_Directory (Working);
      Ada.Directories.Copy_File (Original_Path, Working & "/coordinator.database");
      S.Open (Database, Working & "/coordinator.database", True, Result);
      Check ("open isolated recovery dispatch component fixture");
      Write ("expected.json", RC.Encode_Request (Recovery_Context.Native));
      Write ("database.txt", S.Location (Database));
      Write ("outcome.json", Outcome_JSON (State));
      Write ("mode.txt", (if Negative then "negative" elsif Case_Number = 2 then "response-loss" else "normal"));
      Native.Initialize (Runner, Fixture_Program, Working);
      Quality_Manager.Integrations.Processes.Set_Fence (Reentrant_Fence'Unrestricted_Access);
      Quality_Manager.Dispatch.Recover_Qualified (Database, Runner, Recovery_Context, Now, Outcome, Result);
      Quality_Manager.Integrations.Processes.Set_Fence (null);
      Check ("recovery refuses a reentrant store cancellation monitor", Incompatible_Contract);
      Assert (not Ada.Directories.Exists (Working & "/applied.txt"), "refused recovery never invokes simulated owner");
      Changed.Native (RC.Preimage_SHA256) := Digest ("substituted recovery originals");
      Quality_Manager.Dispatch.Recover_Qualified (Database, Runner, Changed, Now, Outcome, Result);
      Check ("recovery journal rejects substituted complete evidence", Integrity_Error);
      Quality_Manager.Dispatch.Recover_Qualified (Database, Runner, Recovery_Context, Now, Outcome, Result);
      if Case_Number = 2 then
         Check ("lost native response retains pending recovery", Invalid_Request);
         Assert (Ada.Directories.Exists (Working & "/settled.json"), "simulated native outcome precedes response loss");
         S.Read_Recovery_Outcome
           (Database, To_String (Recovery_Context.Native (RC.Recovery_Operation)), Retained, Code, Result);
         Check ("response loss invents no coordinator recovery result", Not_Found);
         Quality_Manager.Dispatch.Recover_Qualified (Database, Runner, Recovery_Context, Now, Outcome, Result);
      end if;
      Check ("reconcile immutable native recovery result", (if Negative then Negative_Result else Success));
      Assert (Outcome.State =
                (if Case_Number = 3 then Native.Aborted elsif Case_Number = 4 then Native.Intervention_Required
                 else Native.Restored), "recovery retains its explicit native terminal state");
      S.Read_Recovery_Outcome
        (Database, To_String (Recovery_Context.Native (RC.Recovery_Operation)), Retained, Code, Result);
      Check ("read retained native recovery outcome");
      Assert (To_String (Retained) = Outcome_JSON (State) & ASCII.LF and then Code = (if Negative then 6 else 0),
              "coordinator retains complete original stdout and process status");
      S.Record_Recovery_Outcome
        (Database, To_String (Recovery_Context.Native (RC.Recovery_Operation)), To_String (Retained), Code, Result);
      Check ("exact recovery outcome publication is idempotent");
      S.Record_Recovery_Outcome
        (Database, To_String (Recovery_Context.Native (RC.Recovery_Operation)),
         To_String (Retained) & ASCII.LF, Code, Result);
      Check ("recovery cannot change original outcome bytes on replay", Integrity_Error);
      S.Put
        (Database, (Kind => S.Event_Record,
                    Entity_Key => To_Unbounded_String
                      ("approval-rejection:" & To_String (Recovery_Context.Recovery_Approval)),
                    State => To_Unbounded_String ("REJECTED"), Payload => To_Unbounded_String ("revoked after outcome"),
                    Terminal => True, Generation => 1, others => <>), Result);
      Check ("revoke already consumed recovery approval");
      Write ("developer.txt", "later unrelated developer bytes");
      Native.Initialize (Offline, "/bin/false");
      Quality_Manager.Dispatch.Recover_Qualified (Database, Offline, Recovery_Context, Now + 1_000, Outcome, Result);
      Check
        ("completed recovery needs no executable or live grant", (if Negative then Negative_Result else Success));
      Assert (Read ("developer.txt") = "later unrelated developer bytes"
              and then Read ("applied.txt") = "one explicitly simulated native restoration",
              "historical recovery cannot invoke or replace later unrelated developer files");
      Check_Maintenance;
      S.Read_Recovery_Authorization
        (Database, To_String (Recovery_Context.Native (RC.Recovery_Operation)), Historical, Historical_Id, Result);
      Check ("read original historical recovery decision after revocation");
      Assert (Historical = First_Reply and then Historical_Id = Authorization_Id,
              "historical decision reads never renew original authorization");
      S.Read (Database, To_String (Recovery_Context.Work_Id), Row, Result);
      Check ("read work after recovery reconciliation");
      Assert (To_String (Row.State) = Integration_Recovery'Image,
              "restoration never changes failed remediation to verified success");
      S.Close (Database, Result);
      Check ("close recovery dispatch fixture");
   end Exercise;
begin
   Assert (Directory'Length > 0, "recovery dispatch has a private component fixture root");
   S.Read_Recovery_Authorization
     (Local_Store, To_String (Recovery_Context.Native (RC.Recovery_Operation)), Retained, Authorization_Id, Result);
   Check ("resolve the original durable recovery authorization identity");
   S.Close (Local_Store, Result);
   Check ("close recovery fixture before coherent component copies");
   for Case_Number in 1 .. 4 loop Exercise (Case_Number); end loop;
   S.Open (Local_Store, Original_Path, True, Result);
   Check ("restore original recovery authority fixture");
   Ada.Directories.Delete_Tree (Directory);
end Check_Dispatch;
