separate (QM_Native_Workflow_Tests)
procedure Check_Project_Onboarding
  (Database_Path, Root : String; Native : Quality_Manager.Native_Workflows.Plan) is
   package O renames Quality_Manager.Project_Onboarding;
   package C renames Quality_Manager.Config;
   package Policy renames Quality_Manager.Policies;
   package Store_API renames Quality_Manager.Storage;
   package Q renames Quality_Manager.Results;
   use type C.Project_Mode;
   use type Policy.Permission;
   use type Q.Result_Kind;
   use type Interfaces.Unsigned_64;
   Store : Store_API.Store;
   Result : Q.Operation_Result;
   Value, Again : O.Snapshot;
   Empty : Quality_Manager.Native_Workflows.Plan;
   Global : Policy.Policy_Set;
   Requested : O.Preferences;
   Effective : Policy.Policy_Set;
   Rows : Store_API.Entity_Vectors.Vector;
   Project_Key : Quality_Manager.Identities.Project_Key :=
     (To_Unbounded_String ("explicit-synthetic-AQ-registry-fixture"), 7, To_Unbounded_String (Root));
   Native_Before : constant String := Tree (Root);
   Original_Identity : Unbounded_String;
   Won_A, Won_B : Boolean := False;
   Observation : constant Store_API.Schema.Project :=
     (Key => Project_Key, Enabled => True, Last_Assessment_Run => 42,
      Last_Source_Fingerprint => To_Unbounded_String ("assessment-after-onboarding"));
   procedure Check_History (Expected : Natural) is
   begin
      O.History (Store, Project_Key, Rows, Result);
      Assert (Result.Kind = Q.Success and then Natural (Rows.Length) = Expected,
              "onboarding current state and immutable history advance together: " & Q.Message (Result));
   end Check_History;
begin
   Global.Digest := To_Unbounded_String ("explicit-synthetic-global-policy");
   Global.Permissions := [others => Policy.Allowed];
   Assert (not O.Ready (Value) and then O.Mode (Value) = C.Observe and then O.Revision (Value) = 0,
           "empty onboarding evidence has conservative defaults");
   Effective := O.Effective (Value, C.Autonomous, Global);
   for Action in Policy.Action_Kind loop
      Assert (Effective.Permissions (Action) = Policy.Denied, "missing onboarding evidence grants no action");
   end loop;
   Store_API.Open (Store, Database_Path, True, Result, Require_Existing => True);
   Assert (Result.Kind = Q.Success, "open real existing coordinator for onboarding fixture");
   O.Read (Store, Project_Key, Value, Result);
   Assert (Result.Kind = Q.Not_Found and then not O.Ready (Value), "missing onboarding is explicit");
   O.Register (Store, Project_Key, Empty, "onboard-unproven", C.Autonomous, Global, Value, Result);
   Assert (Result.Kind /= Q.Success and then not O.Ready (Value), "unproven native identity cannot be onboarded");
   Project_Key.Canonical_Path := To_Unbounded_String (Root & "/substituted");
   O.Register (Store, Project_Key, Native, "onboard-wrong-project", C.Autonomous, Global, Value, Result);
   Assert (Result.Kind /= Q.Success and then not O.Ready (Value), "native plan must name the exact project root");
   Project_Key.Canonical_Path := To_Unbounded_String (Root);
   O.Register (Store, Project_Key, Native, "", C.Autonomous, Global, Value, Result);
   Assert (Result.Kind /= Q.Success, "onboarding requires an exact replay identity");
   O.Register (Store, Project_Key, Native, "onboard-initial", C.Autonomous, Global, Value, Result);
   Assert (Result.Kind = Q.Success and then O.Ready (Value) and then O.Mode (Value) = C.Observe
           and then O.Revision (Value) = 1,
           "onboarding defaults to Observe despite a higher global ceiling: " & Q.Message (Result));
   declare
      Owner : S.Store;
      Status : E.Error_Info;
   begin
      S.Open_To_Read (Owner, Root, Status);
      Assert (E.Is_Ok (Status), "owning SDK independently reads actual existing identity");
      Original_Identity := To_Unbounded_String (S.Project_Id (Owner));
      S.Close (Owner);
   end;
   Assert (O.Native_Identity (Value) = To_String (Original_Identity),
           "coordinator retains actual existing SDK identity instead of deriving one from source or AQ metadata");
   Effective := O.Effective (Value, C.Autonomous, Global);
   Assert (Effective.Permissions (Policy.Run_Quality_Check) = Policy.Allowed
           and then Effective.Permissions (Policy.Execute_Isolated_Changes) = Policy.Denied
           and then Effective.Permissions (Policy.Integrate_Conflict_Free_Changes) = Policy.Denied,
           "Observe permits assessment while withholding execution and integration");
   Check_History (1);
   O.Register (Store, Project_Key, Native, "onboard-initial", C.Autonomous, Global, Again, Result);
   Assert (Result.Kind = Q.Success and then O.Revision (Again) = 1, "exact registration replay appends no event");
   Check_History (1);
   Requested.Mode := C.Autonomous;
   O.Update (Store, Project_Key, 1, Requested, "onboard-too-high", C.Observe, Global, Again, Result);
   Assert (Result.Kind /= Q.Success, "project mode cannot expand the current global ceiling");
   Check_History (1);
   Requested.Mode := C.Supervised;
   O.Update (Store, Project_Key, 1, Requested, "onboard-supervised", C.Autonomous, Global, Value, Result);
   Assert (Result.Kind = Q.Success and then O.Mode (Value) = C.Supervised and then O.Revision (Value) = 2,
           "supervised preference update is durable and revision fenced: " & Q.Message (Result));
   Effective := O.Effective (Value, C.Autonomous, Global);
   Assert (Effective.Permissions (Policy.Integrate_Conflict_Free_Changes) = Policy.Human_Authorization,
           "Supervised retains manual integration even when global integration permits more");
   O.Update (Store, Project_Key, 1, Requested, "onboard-stale", C.Autonomous, Global, Again, Result);
   Assert (Result.Kind /= Q.Success, "stale concurrent revision cannot replace current preferences");
   Check_History (2);
   O.Update (Store, Project_Key, 1, Requested, "onboard-supervised", C.Autonomous, Global, Again, Result);
   Assert (Result.Kind = Q.Success and then O.Revision (Again) = 2, "exact preference replay is idempotent");
   Requested.Mode := C.Autonomous;
   O.Update (Store, Project_Key, 1, Requested, "onboard-supervised", C.Autonomous, Global, Again, Result);
   Assert (Result.Kind /= Q.Success, "changed request cannot reuse a retained operation identity");
   Check_History (2);
   Requested.Permissions (Policy.Publish_Release) := Policy.Denied;
   Global.Permissions (Policy.Modify_Test_Integrity) := Policy.Denied;
   O.Update (Store, Project_Key, 2, Requested, "onboard-autonomous", C.Autonomous, Global, Value, Result);
   Assert (Result.Kind = Q.Success and then O.Mode (Value) = C.Autonomous and then O.Revision (Value) = 3,
           "autonomous preference remains bounded configuration, not an activation grant");
   Effective := O.Effective (Value, C.Autonomous, Global);
   Assert (Effective.Permissions (Policy.Publish_Release) = Policy.Denied
           and then Effective.Permissions (Policy.Modify_Test_Integrity) = Policy.Denied,
           "both global and project restrictions remain effective");
   Effective := O.Effective (Value, C.Observe, Global);
   Assert (Effective.Permissions (Policy.Execute_Isolated_Changes) = Policy.Denied,
           "later global restriction overrides previously saved project preferences");
   Requested.Mode := C.Disabled;
   O.Update (Store, Project_Key, 3, Requested, "onboard-disabled", C.Autonomous, Global, Value, Result);
   Assert (Result.Kind = Q.Success and then O.Revision (Value) = 4, "Disabled preferences persist normally");
   Effective := O.Effective (Value, C.Autonomous, Global);
   for Action in Policy.Action_Kind loop
      Assert (Effective.Permissions (Action) = Policy.Denied, "Disabled permits no scheduled action");
   end loop;
   O.Register (Store, Project_Key, Native, "onboard-discovery-repeat", C.Autonomous, Global, Again, Result);
   Assert (Result.Kind = Q.Success and then O.Mode (Again) = C.Disabled and then O.Revision (Again) = 4,
           "repeated discovery cannot reset saved project policy to defaults");
   Store_API.Records.Save (Store, Observation, Result);
   Assert (Result.Kind = Q.Success, "assessment observation refresh still uses its owning persistence API");
   O.Read (Store, Project_Key, Again, Result);
   Assert (Result.Kind = Q.Success and then O.Mode (Again) = C.Disabled and then O.Revision (Again) = 4
           and then O.Native_Identity (Again) = To_String (Original_Identity),
           "assessment refresh preserves actual onboarding preferences, revision and native owner identity");
   Check_History (4);
   Store_API.Close (Store, Result);
   Store_API.Open (Store, Database_Path, False, Result, Require_Existing => True);
   Assert (Result.Kind = Q.Success, "reopen real onboarding data read-only after restart");
   O.Read (Store, Project_Key, Again, Result);
   Assert (Result.Kind = Q.Success and then O.Mode (Again) = C.Disabled and then O.Revision (Again) = 4,
           "saved project preferences survive restart");
   Check_History (4);
   O.Update (Store, Project_Key, 4, Requested, "onboard-read-only", C.Autonomous, Global, Again, Result);
   Assert (Result.Kind /= Q.Success, "read-only coordinator cannot change policy or append history");
   Check_History (4);
   Store_API.Close (Store, Result);
   Store_API.Open (Store, Database_Path, True, Result, Require_Existing => True);
   Assert (Result.Kind = Q.Success, "reopen writable isolated store for concurrent preference updates");
   declare
      protected Start_Line is
         procedure Arrive;
         entry Go;
      private
         Arrived : Natural := 0;
      end Start_Line;
      protected body Start_Line is
         procedure Arrive is
         begin
            Arrived := Arrived + 1;
         end Arrive;
         entry Go when Arrived = 2 is
         begin
            null;
         end Go;
      end Start_Line;
      task Worker_A;
      task Worker_B;
      task body Worker_A is
         Local : O.Snapshot;
         Status : Q.Operation_Result;
         Preference : O.Preferences;
      begin
         Preference.Mode := C.Observe;
         Start_Line.Arrive;
         Start_Line.Go;
         O.Update (Store, Project_Key, 4, Preference, "onboard-concurrent-a", C.Autonomous, Global, Local, Status);
         Won_A := Status.Kind = Q.Success;
      end Worker_A;
      task body Worker_B is
         Local : O.Snapshot;
         Status : Q.Operation_Result;
         Preference : O.Preferences;
      begin
         Preference.Mode := C.Supervised;
         Start_Line.Arrive;
         Start_Line.Go;
         O.Update (Store, Project_Key, 4, Preference, "onboard-concurrent-b", C.Autonomous, Global, Local, Status);
         Won_B := Status.Kind = Q.Success;
      end Worker_B;
   begin
      null;
   end;
   Assert (Won_A xor Won_B, "exactly one concurrent preference writer receives success");
   O.Read (Store, Project_Key, Value, Result);
   Assert (Result.Kind = Q.Success and then O.Revision (Value) = 5,
           "two competing writers advance the shared revision exactly once");
   Check_History (5);
   declare
      Current_Row, After_Row : Store_API.Stored_Entity;
      Event, Metadata : D.Document;
      Error : Jsonlib.Errors.Error_Info;
      Bytes : Unbounded_String;
      Reference, Original_Reference : Unbounded_String;
      Event_Binding : Unbounded_String;
   begin
      Store_API.Read (Store, Store_API.Project_Record_Key (Project_Key), Current_Row, Result);
      Assert (Result.Kind = Q.Success, "capture current record before deliberate failed history publication");
      Jsonlib.Parsers.Parse (To_String (Rows.Last_Element.Payload), Event, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "inspect actual retained history reference");
      Original_Reference := To_Unbounded_String (Field (Event, "snapshot"));
      Event_Binding := To_Unbounded_String (Field (Event, "request_sha256"));
      Store_API.Read_Onboarding_Content (Store, "bad", Bytes, Result);
      Assert (Result.Kind /= Q.Success and then Length (Bytes) = 0, "malformed content reference fails closed");
      Store_API.Read_Onboarding_Content (Store, [1 .. 64 => '0'], Bytes, Result);
      Assert (Result.Kind /= Q.Success and then Length (Bytes) = 0, "missing immutable content is not partial success");
      Store_API.Read_Onboarding_Content (Store, To_String (Original_Reference), Bytes, Result);
      Assert (Result.Kind = Q.Success, "read complete current snapshot through the owning blob interface");
      Jsonlib.Parsers.Parse (To_String (Bytes), Metadata, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "decode actual immutable snapshot for isolated failure injection");
      Text (Metadata, "evidence_sha256", [1 .. 64 => 'b']);
      Bytes := To_Unbounded_String
        (Jsonlib.Serializers.To_String (Metadata, (Sort_Members => True, others => <>)));
      Reference := To_Unbounded_String (GNAT.SHA256.Digest (To_String (Bytes)));
      Store_API.Commit_Project_Onboarding
        (Store, Project_Key, To_String (Original_Reference), To_String (Bytes),
         "onboarding-event:" & String'(1 .. 900 => 'x'), Jsonlib.Serializers.To_String (Event),
         To_String (Event_Binding), Result);
      Assert (Result.Kind /= Q.Success, "oversized history publication must fail within the existing page limit");
      Store_API.Read (Store, Store_API.Project_Record_Key (Project_Key), After_Row, Result);
      Assert (Result.Kind = Q.Success and then After_Row.Payload = Current_Row.Payload
              and then After_Row.Generation = Current_Row.Generation,
              "failed history publication rolls back the current record and its generation");
      Store_API.Read_Onboarding_Content (Store, To_String (Reference), Bytes, Result);
      Assert (Result.Kind /= Q.Success and then Length (Bytes) = 0,
              "failed history publication exposes no newly staged content or chunks");
      Check_History (5);
   end;
   Requested.Mode := C.Observe;
   O.Update (Store, Project_Key, 5, Requested, "onboard-after-rollback", C.Autonomous, Global, Value, Result);
   Assert (Result.Kind = Q.Success and then O.Revision (Value) = 6,
           "normal updates recover after rolled-back publication without losing identities or counters");
   Check_History (6);
   declare
      Broken : Store_API.Stored_Entity := Rows.Last_Element;
      Text : constant String := To_String (Broken.Entity_Key);
   begin
      Broken.Entity_Key := To_Unbounded_String (Text (Text'First .. Text'Last - 64) & String'(1 .. 64 => '0'));
      Broken.Payload := To_Unbounded_String ("{""schema_version"":99,""kind"":""project-onboarding-event-v1""}");
      Store_API.Put (Store, Broken, Result);
      Assert (Result.Kind = Q.Success, "retain explicit isolated future-format corruption fixture");
      O.History (Store, Project_Key, Rows, Result);
      Assert (Result.Kind /= Q.Success and then Rows.Is_Empty, "incompatible history cannot return a valid prefix");
      O.Read (Store, Project_Key, Value, Result);
      Assert (Result.Kind /= Q.Success and then not O.Ready (Value), "inconsistent history grants no valid snapshot");
      Effective := O.Effective (Value, C.Autonomous, Global);
      for Action in Policy.Action_Kind loop
         Assert (Effective.Permissions (Action) = Policy.Denied, "inconsistent evidence grants no effective action");
      end loop;
   end;
   Store_API.Close (Store, Result);
   Assert (Tree (Root) = Native_Before, "onboarding never mutates existing native tasks, identity or project sources");
end Check_Project_Onboarding;
