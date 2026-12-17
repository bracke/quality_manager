with Ada.Characters.Handling;
with Ada.IO_Exceptions;
with Ada.Strings.Fixed;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Quality_Manager.Release_Policy;

package body Quality_Manager.Project_Onboarding is
   use Ada.Strings.Unbounded;
   package D renames Jsonlib.Documents;
   package S renames Quality_Manager.Storage;
   package P renames Quality_Manager.Policies;
   package C renames Quality_Manager.Config;
   use Quality_Manager.Results;
   use type D.Value_Kind;
   use type C.Project_Mode;
   use type S.Record_Kind;
   use type Interfaces.Unsigned_64;
   Invalid_Input : exception;
   Maximum_History : constant := 100_000;

   procedure Require (Condition : Boolean) is
   begin
      if not Condition then raise Invalid_Input; end if;
   end Require;
   procedure Parse (Text : String; Doc : in out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Text, Doc, Error,
         (Max_Depth => 16, Max_Length => 1_048_576, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error) and then Doc.Kind (Doc.Root) = D.Object_Value);
   end Parse;
   function Member (Doc : D.Document; Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Doc.Member (Doc.Root, Name);
   begin
      Require (D.Is_Present (Node) and then Doc.Kind (Node) = Kind);
      return Node;
   end Member;
   function Text (Doc : D.Document; Name : String) return String is
     (Doc.As_String (Member (Doc, Name, D.String_Value)));
   function Number (Doc : D.Document; Name : String) return Interfaces.Unsigned_64 is
      Value : constant Long_Long_Integer := Doc.As_Integer (Member (Doc, Name, D.Integer_Value));
   begin
      Require (Value >= 0);
      return Interfaces.Unsigned_64 (Value);
   end Number;
   procedure Text (Doc : in out D.Document; Name, Value : String) is
   begin
      Doc.Set_Member (Doc.Root, Name, Doc.New_String (Value));
   end Text;
   function Canonical (Doc : D.Document; Node : D.Node) return String is
     (Jsonlib.Serializers.To_String (Doc, Node, (Sort_Members => True, others => <>)));
   function Digest (Value : String) return Boolean is
     (Value'Length = 64 and then (for all Char of Value => Char in '0' .. '9' | 'a' .. 'f'));
   function Mode_Name (Value : C.Project_Mode) return String is
     (Ada.Characters.Handling.To_Lower (Value'Image));
   function Permission_Name (Value : P.Permission) return String is
     (Ada.Characters.Handling.To_Lower (Value'Image));
   function Permission_Document (Value : P.Permission_Map) return D.Document is
   begin
      return Doc : D.Document do
         Doc.Set_Root (Doc.New_Object);
         for Action in P.Action_Kind loop
            Text (Doc, Action'Image, Permission_Name (Value (Action)));
         end loop;
      end return;
   end Permission_Document;
   function Permission_Text (Value : P.Permission_Map) return String is
      Doc : constant D.Document := Permission_Document (Value);
   begin
      return Canonical (Doc, Doc.Root);
   end Permission_Text;
   function Policy_Digest (Value : Preferences) return String is
     (Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value ("project-preferences-v1"),
          Quality_Manager.Identities.Text_Value (Mode_Name (Value.Mode)),
          Quality_Manager.Identities.Text_Value (Permission_Text (Value.Permissions))]));
   function Event_Prefix (Project : Quality_Manager.Identities.Project_Key) return String is
     ("onboarding-event:" & GNAT.SHA256.Digest (S.Project_Record_Key (Project)) & ":");
   function Event_Key (Project : Quality_Manager.Identities.Project_Key; Operation : String) return String is
     (Event_Prefix (Project) & GNAT.SHA256.Digest (Operation));
   function Ready (Value : Snapshot) return Boolean is (Value.Valid);
   function Mode (Value : Snapshot) return C.Project_Mode is (Value.Saved.Mode);
   function Revision (Value : Snapshot) return Interfaces.Unsigned_64 is (Value.Number);
   function Native_Identity (Value : Snapshot) return String is (To_String (Value.Native_Id));

   function Head_Digest
     (Project : Quality_Manager.Identities.Project_Key; Value : Snapshot;
      Previous, Request : String) return String is
     (Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value ("project-onboarding-history-v1"),
          Quality_Manager.Identities.Text_Value (S.Project_Record_Key (Project)),
          Quality_Manager.Identities.Number_Value (Value.Number),
          Quality_Manager.Identities.Text_Value (Previous),
          Quality_Manager.Identities.Text_Value (Native_Identity (Value)),
          Quality_Manager.Identities.Text_Value (Policy_Digest (Value.Saved)),
          Quality_Manager.Identities.Text_Value (To_String (Value.Evidence_SHA256)),
          Quality_Manager.Identities.Text_Value (Request)]));

   procedure Decode
     (Doc : D.Document; Project : Quality_Manager.Identities.Project_Key; Value : out Snapshot) is
      Permissions : D.Document;
      Node : constant D.Node := Member (Doc, "permissions", D.Object_Value);
   begin
      Value := (others => <>);
      Require (Doc.Length (Doc.Root) = 13 and then Number (Doc, "schema_version") = 1
               and then Text (Doc, "kind") = "project-onboarding-v1"
               and then Doc.As_Boolean (Member (Doc, "configuration_only", D.Boolean_Value)));
      Value.Saved.Mode := C.Project_Mode'Value (Text (Doc, "mode"));
      Require (Text (Doc, "mode") = Mode_Name (Value.Saved.Mode));
      Permissions.Set_Root (Permissions.Copy (Doc, Node));
      Require (Permissions.Length (Permissions.Root) = P.Action_Kind'Pos (P.Action_Kind'Last) + 1);
      for Action in P.Action_Kind loop
         Value.Saved.Permissions (Action) := P.Permission'Value (Text (Permissions, Action'Image));
         Require (Text (Permissions, Action'Image) = Permission_Name (Value.Saved.Permissions (Action)));
      end loop;
      Value.Number := Number (Doc, "revision");
      Value.Native_Id := To_Unbounded_String (Text (Doc, "native_identity"));
      Value.Evidence_SHA256 := To_Unbounded_String (Text (Doc, "evidence_sha256"));
      Value.Head := To_Unbounded_String (Text (Doc, "history_head"));
      Require (Value.Number > 0 and then Length (Value.Native_Id) in 1 .. 128
               and then Digest (To_String (Value.Evidence_SHA256))
               and then Digest (Text (Doc, "request_sha256")) and then Digest (Text (Doc, "operation_sha256"))
               and then Text (Doc, "policy_sha256") = Policy_Digest (Value.Saved)
               and then To_String (Value.Head) =
                 Head_Digest (Project, Value, Text (Doc, "previous_head"), Text (Doc, "request_sha256")));
      Value.Metadata_SHA256 := To_Unbounded_String (GNAT.SHA256.Digest (Canonical (Doc, Doc.Root)));
      Value.Valid := True;
   end Decode;

   procedure Current
     (Store : in out S.Store; Project : Quality_Manager.Identities.Project_Key;
      Value : out Snapshot; Result : out Operation_Result) is
      Row : S.Stored_Entity;
      Doc, Metadata, Key : D.Document;
      Node : D.Node;
   begin
      Value := (others => <>);
      S.Read (Store, S.Project_Record_Key (Project), Row, Result);
      if Result.Kind /= Success then return; end if;
      Require (Row.Kind = S.Project_Record and then not Row.Terminal);
      Parse (To_String (Row.Payload), Doc);
      Node := Member (Doc, "project", D.Object_Value);
      Key.Set_Root (Key.Copy (Doc, Node));
      Require (Key.Length (Key.Root) = 3
               and then Text (Key, "quality_database_id") = To_String (Project.Quality_Database_Id)
               and then Number (Key, "quality_project_id") = Interfaces.Unsigned_64 (Project.Quality_Project_Id)
               and then Text (Key, "canonical_path") = To_String (Project.Canonical_Path));
      Node := Doc.Member (Doc.Root, "onboarding");
      if not D.Is_Present (Node) then
         Result := Make_Result (Not_Found, "project has no persisted onboarding preferences");
         return;
      end if;
      Require (Doc.Kind (Node) = D.String_Value);
      declare
         Bytes : Unbounded_String;
      begin
         S.Read_Onboarding_Content (Store, Doc.As_String (Node), Bytes, Result);
         if Result.Kind /= Success then return; end if;
         Parse (To_String (Bytes), Metadata);
      end;
      Decode (Metadata, Project, Value);
      Result := Make_Result (Success);
   exception
      when Invalid_Input | Constraint_Error =>
         Value := (others => <>);
         Result := Make_Result (Integrity_Error, "inconsistent onboarding metadata", "qm.onboarding.metadata");
   end Current;

   procedure Load_History
     (Store : in out S.Store; Project : Quality_Manager.Identities.Project_Key;
      Values : out S.Entity_Vectors.Vector; Last : out Snapshot; Result : out Operation_Result) is
      Rows : S.Entity_Vectors.Vector;
      Previous : Snapshot;
      Prefix : constant String := Event_Prefix (Project);
   begin
      Values.Clear;
      Last := (others => <>);
      S.List (Store, S.Event_Record, Rows, Maximum_History, Result);
      if Result.Kind /= Success then return; end if;
      for Row of Rows loop
         if Ada.Strings.Fixed.Index (To_String (Row.Entity_Key), Prefix) = 1 then
            declare
               Doc, Metadata : D.Document;
            begin
               Parse (To_String (Row.Payload), Doc);
               Require (Row.Terminal and then Doc.Length (Doc.Root) = 6
                        and then Number (Doc, "schema_version") = 1
                        and then Text (Doc, "kind") = "project-onboarding-event-v1"
                        and then Text (Doc, "project_key") = S.Project_Record_Key (Project)
                        and then Doc.As_Boolean (Member (Doc, "configuration_only", D.Boolean_Value)));
               declare
                  Bytes : Unbounded_String;
               begin
                  S.Read_Onboarding_Content (Store, Text (Doc, "snapshot"), Bytes, Result);
                  Require (Result.Kind = Success);
                  Parse (To_String (Bytes), Metadata);
               end;
               Decode (Metadata, Project, Last);
               Require (Last.Number = Previous.Number + 1
                        and then Text (Metadata, "previous_head") = To_String (Previous.Head)
                        and then Text (Metadata, "request_sha256") = Text (Doc, "request_sha256")
                        and then To_String (Row.Entity_Key) = Prefix & Text (Metadata, "operation_sha256")
                        and then (not Previous.Valid or else Native_Identity (Last) = Native_Identity (Previous)));
               Values.Append (Row);
               Previous := Last;
            end;
         end if;
      end loop;
      Result := Make_Result (Success);
   exception
      when Invalid_Input | Constraint_Error =>
         Values.Clear;
         Last := (others => <>);
         Result := Make_Result (Integrity_Error, "inconsistent onboarding history", "qm.onboarding.history");
   end Load_History;

   procedure Read
     (Store : in out S.Store; Project : Quality_Manager.Identities.Project_Key;
      Value : out Snapshot; Result : out Operation_Result) is
      Values : S.Entity_Vectors.Vector;
      Last : Snapshot;
   begin
      Current (Store, Project, Value, Result);
      if Result.Kind /= Success then return; end if;
      Load_History (Store, Project, Values, Last, Result);
      if Result.Kind /= Success then Value := (others => <>); return; end if;
      if not Last.Valid or else Last.Metadata_SHA256 /= Value.Metadata_SHA256 then
         Value := (others => <>);
         Result := Make_Result (Not_Ready, "onboarding metadata and history do not share the same current head");
      end if;
   end Read;

   procedure History
     (Store : in out S.Store; Project : Quality_Manager.Identities.Project_Key;
      Values : out S.Entity_Vectors.Vector; Result : out Operation_Result) is
      Last : Snapshot;
   begin
      Load_History (Store, Project, Values, Last, Result);
   end History;

   function Request_Digest
     (Project : Quality_Manager.Identities.Project_Key; Expected : Interfaces.Unsigned_64;
      Requested : Preferences; Operation : String; Global_Mode : C.Project_Mode;
      Global : P.Policy_Set) return String is
     (Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value ("project-preference-request-v1"),
          Quality_Manager.Identities.Text_Value (S.Project_Record_Key (Project)),
          Quality_Manager.Identities.Number_Value (Expected),
          Quality_Manager.Identities.Text_Value (Policy_Digest (Requested)),
          Quality_Manager.Identities.Text_Value (Operation),
          Quality_Manager.Identities.Text_Value (Mode_Name (Global_Mode)),
          Quality_Manager.Identities.Text_Value (Permission_Text (Global.Permissions))]));

   procedure Save
     (Store : in out S.Store; Project : Quality_Manager.Identities.Project_Key;
      Prior : Snapshot; Requested : Preferences; Native_Id, Evidence, Operation, Binding : String;
      Value : out Snapshot; Result : out Operation_Result) is
      Metadata, Event : D.Document;
      Permissions : constant D.Document := Permission_Document (Requested.Permissions);
      Next_Value : Snapshot := Prior;
   begin
      Require (Operation'Length in 1 .. 256 and then (for all Char of Operation => Char >= ' ')
               and then Prior.Number < Interfaces.Unsigned_64 (Long_Long_Integer'Last));
      Next_Value.Saved := Requested;
      Next_Value.Native_Id := To_Unbounded_String (Native_Id);
      Next_Value.Evidence_SHA256 := To_Unbounded_String (Evidence);
      Next_Value.Number := Prior.Number + 1;
      Metadata.Set_Root (Metadata.New_Object);
      Metadata.Set_Member (Metadata.Root, "schema_version", Metadata.New_Integer (1));
      Text (Metadata, "kind", "project-onboarding-v1");
      Text (Metadata, "native_identity", Native_Id);
      Text (Metadata, "mode", Mode_Name (Requested.Mode));
      Metadata.Set_Member (Metadata.Root, "permissions", Metadata.Copy (Permissions, Permissions.Root));
      Text (Metadata, "policy_sha256", Policy_Digest (Requested));
      Text (Metadata, "evidence_sha256", Evidence);
      Metadata.Set_Member (Metadata.Root, "configuration_only", Metadata.New_Boolean (True));
      Metadata.Set_Member (Metadata.Root, "revision", Metadata.New_Integer (Long_Long_Integer (Next_Value.Number)));
      Text (Metadata, "previous_head", To_String (Prior.Head));
      Text (Metadata, "history_head", Head_Digest (Project, Next_Value, To_String (Prior.Head), Binding));
      Text (Metadata, "request_sha256", Binding);
      Text (Metadata, "operation_sha256", GNAT.SHA256.Digest (Operation));
      Event.Set_Root (Event.New_Object);
      Event.Set_Member (Event.Root, "schema_version", Event.New_Integer (1));
      Text (Event, "kind", "project-onboarding-event-v1");
      Text (Event, "project_key", S.Project_Record_Key (Project));
      Text (Event, "request_sha256", Binding);
      Event.Set_Member (Event.Root, "configuration_only", Event.New_Boolean (True));
      Event.Set_Member (Event.Root, "snapshot", Event.Copy (Metadata, Metadata.Root));
      S.Commit_Project_Onboarding
        (Store, Project, To_String (Prior.Metadata_SHA256), Canonical (Metadata, Metadata.Root),
         Event_Key (Project, Operation), Canonical (Event, Event.Root), Binding, Result);
      if Result.Kind = Success then Read (Store, Project, Value, Result); else Value := (others => <>); end if;
   end Save;

   procedure Register
     (Store : in out S.Store; Project : Quality_Manager.Identities.Project_Key;
      Native : Quality_Manager.Native_Workflows.Plan; Operation : String;
      Global_Mode : C.Project_Mode; Global_Policy : P.Policy_Set;
      Value : out Snapshot; Result : out Operation_Result) is
      Encoded, Request, Observed, Policy : D.Document;
      Prior : Snapshot;
      Initial : Preferences;
      Bound : P.Policy_Set;
   begin
      Value := (others => <>);
      Require (Operation'Length in 1 .. 256 and then Quality_Manager.Native_Workflows.Ready (Native));
      Parse (Quality_Manager.Native_Workflows.Encode (Native), Encoded);
      Parse (Text (Encoded, "request_json"), Request);
      Parse (Text (Encoded, "observation_json"), Observed);
      declare
         Bytes : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Text (Encoded, "policy_path"));
      begin
         Require (GNAT.SHA256.Digest (Bytes) = Text (Encoded, "policy_sha256"));
         Parse (Bytes, Policy);
      end;
      Require (Text (Observed, "state") = "existing"
               and then Text (Request, "project_path") = To_String (Project.Canonical_Path)
               and then Text (Observed, "project_path") = To_String (Project.Canonical_Path)
               and then Text (Observed, "project_identity")'Length in 1 .. 128
               and then Text (Policy, "coordinator_identity") = S.Identity (Store)
               and then Text (Policy, "coordinator_database") = S.Location (Store)
               and then Length (Project.Quality_Database_Id) > 0);
      Read (Store, Project, Prior, Result);
      if Result.Kind = Success then
         Require (Native_Identity (Prior) = Text (Observed, "project_identity"));
         Value := Prior;
         return;
      end if;
      Require (Result.Kind = Not_Found);
      Initial.Mode := C.Project_Mode'Min (C.Observe, Global_Mode);
      Bound := P.Intersect
        (Global_Policy, (Permissions => Initial.Permissions, Digest => To_Unbounded_String ("initial")));
      Initial.Permissions := Bound.Permissions;
      Save (Store, Project, Prior, Initial, Text (Observed, "project_identity"),
            Quality_Manager.Native_Workflows.Fingerprint (Native), Operation,
            Request_Digest (Project, 0, Initial, Operation, Global_Mode, Global_Policy), Value, Result);
   exception
      when Invalid_Input | Constraint_Error | Ada.IO_Exceptions.Name_Error
        | Ada.IO_Exceptions.Use_Error | Ada.IO_Exceptions.Data_Error =>
         Value := (others => <>);
         Result := Make_Result (Incompatible_Contract, "complete matching existing native inspection required");
   end Register;

   procedure Update
     (Store : in out S.Store; Project : Quality_Manager.Identities.Project_Key;
      Expected_Revision : Interfaces.Unsigned_64; Requested : Preferences; Operation : String;
      Global_Mode : C.Project_Mode; Global_Policy : P.Policy_Set;
      Value : out Snapshot; Result : out Operation_Result) is
      Prior : Snapshot;
      Replay : S.Stored_Entity;
      Doc : D.Document;
      Bounded : Preferences := Requested;
      Bound : P.Policy_Set;
      Binding : constant String := Request_Digest
        (Project, Expected_Revision, Requested, Operation, Global_Mode, Global_Policy);
   begin
      Value := (others => <>);
      Require (Operation'Length in 1 .. 256 and then Requested.Mode <= Global_Mode);
      Read (Store, Project, Prior, Result);
      if Result.Kind /= Success then return; end if;
      S.Read (Store, Event_Key (Project, Operation), Replay, Result);
      if Result.Kind = Success then
         Require (Replay.Kind = S.Event_Record and then Replay.Terminal);
         Parse (To_String (Replay.Payload), Doc);
         Require (Text (Doc, "request_sha256") = Binding);
         Value := Prior;
         return;
      end if;
      Require (Result.Kind = Not_Found and then Expected_Revision = Prior.Number);
      Bound := P.Intersect
        (Global_Policy,
         (Permissions => Requested.Permissions, Digest => To_Unbounded_String (Policy_Digest (Requested))));
      Bounded.Permissions := Bound.Permissions;
      Save (Store, Project, Prior, Bounded, Native_Identity (Prior), To_String (Prior.Evidence_SHA256),
            Operation, Binding, Value, Result);
   exception
      when Invalid_Input | Constraint_Error =>
         Value := (others => <>);
         Result := Make_Result (Invalid_Request, "stale, enlarged or substituted project preference request");
   end Update;

   function Effective
     (Value : Snapshot; Global_Mode : C.Project_Mode; Global_Policy : P.Policy_Set) return P.Policy_Set is
      Project, Ceiling, Result : P.Policy_Set;
      Selected : constant C.Project_Mode := C.Project_Mode'Min (Value.Saved.Mode, Global_Mode);
   begin
      if not Value.Valid then return (Permissions => [others => P.Denied], Digest => Null_Unbounded_String); end if;
      Project := (Permissions => Value.Saved.Permissions, Digest => To_Unbounded_String (Policy_Digest (Value.Saved)));
      Ceiling.Permissions := [others => P.Allowed];
      if Selected = C.Disabled then
         Ceiling.Permissions := [others => P.Denied];
      elsif Selected = C.Observe then
         Ceiling.Permissions := [others => P.Denied];
         Ceiling.Permissions (P.Read_Quality_Reports) := P.Allowed;
         Ceiling.Permissions (P.Run_Quality_Check) := P.Allowed;
         Ceiling.Permissions (P.Use_Planning_Model) := P.Allowed;
      elsif Selected = C.Supervised then
         Ceiling.Permissions (P.Execute_Isolated_Changes) := P.Human_Authorization;
         Ceiling.Permissions (P.Integrate_Conflict_Free_Changes) := P.Human_Authorization;
      end if;
      Ceiling.Digest := To_Unbounded_String (Mode_Name (Selected));
      Result := P.Intersect (P.Intersect (Global_Policy, Project), Ceiling);
      Result.Digest := To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Value.Head)),
          Quality_Manager.Identities.Text_Value (Mode_Name (Selected)),
          Quality_Manager.Identities.Text_Value (Permission_Text (Result.Permissions))]));
      return Result;
   end Effective;
end Quality_Manager.Project_Onboarding;
