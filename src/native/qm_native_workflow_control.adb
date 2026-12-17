with Ada.Command_Line;
with Ada.Directories;
with Ada.IO_Exceptions;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Model_Runner.Errors;
with Model_Runner.Framework.Configuration_Records;
with Model_Runner.Framework.Configurations;
with Model_Runner.Framework.Consistency;
with Model_Runner.Framework.Facts;
with Model_Runner.Framework.Records;
with Model_Runner.Framework.Stores;
with Model_Runner.Framework.Templates;
with Quality_Manager.Config;
with Quality_Manager.Identities;

--  Trusted native-only SDK boundary. The coordinator independently authorizes its exact prepared request.
procedure QM_Native_Workflow_Control is
   package D renames Jsonlib.Documents;
   package E renames Model_Runner.Errors;
   package C renames Model_Runner.Framework.Configurations;
   package F renames Model_Runner.Framework.Facts;
   package R renames Model_Runner.Framework.Records;
   package S renames Model_Runner.Framework.Stores;
   package T renames Model_Runner.Framework.Templates;
   package I renames Quality_Manager.Identities;
   use type D.Value_Kind;
   use type E.Error_Code;
   Refused : exception;
   SDK_Revision : constant String := "5d6137576611350327a96837c9630f16f87ffe1b";
   Operation_Fact : constant String := "qm_initialization_operation";
   Plan_Fact : constant String := "qm_initialization_plan";
   Input : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Store : S.Store;
   Code : E.Error_Info;
   Action, Root, Identity, Configuration, Plan_SHA, Operation_Marker, Plan_Marker : Unbounded_String;
   State : Unbounded_String := To_Unbounded_String ("refused");
   Status : Unbounded_String := To_Unbounded_String ("invalid_request");
   Created : Boolean := False;

   procedure Require (Condition : Boolean; Failure : String := "invalid_request") is
   begin
      if not Condition then
         Status := To_Unbounded_String (Failure);
         raise Refused;
      end if;
   end Require;

   function Read (Path : String; Maximum : Positive) return String is
      File : Ada.Streams.Stream_IO.File_Type;
      use type Ada.Streams.Stream_IO.Count;
   begin
      Ada.Streams.Stream_IO.Open (File, Ada.Streams.Stream_IO.In_File, Path);
      Require (Ada.Streams.Stream_IO.Size (File) <= Ada.Streams.Stream_IO.Count (Maximum), "missing_evidence");
      declare
         Text : String (1 .. Natural (Ada.Streams.Stream_IO.Size (File)));
      begin
         String'Read (Ada.Streams.Stream_IO.Stream (File), Text);
         Ada.Streams.Stream_IO.Close (File);
         return Text;
      end;
   exception
      when Refused | Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error | Ada.IO_Exceptions.End_Error
         | Ada.IO_Exceptions.Data_Error | Ada.IO_Exceptions.Status_Error | Constraint_Error =>
         if Ada.Streams.Stream_IO.Is_Open (File) then Ada.Streams.Stream_IO.Close (File); end if;
         raise;
   end Read;

   function Value (Name : String; Kind : D.Value_Kind) return D.Node is
      Item : constant D.Node := Input.Member (Input.Root, Name);
   begin
      Require (D.Is_Present (Item) and then Input.Kind (Item) = Kind);
      return Item;
   end Value;

   function Text (Name : String) return String is (Input.As_String (Value (Name, D.String_Value)));
   function Flag (Name : String) return Boolean is (Input.As_Boolean (Value (Name, D.Boolean_Value)));
   function Digest (Text : String) return Boolean is
     (Text'Length = 64 and then (for all Char of Text => Char in '0' .. '9' | 'a' .. 'f'));

   procedure Validate_Request is
      Allowed : constant String := "|schema_version|kind|action|project_path|expected_state|"
        & "expected_project_identity|operation_binding|templates_root|generic_sha256|"
        & "development_sha256|expected_plan_sha256|allow_create|";
      use type Ada.Directories.File_Kind;
   begin
      Require (Input.Kind (Input.Root) = D.Object_Value and then Input.Length (Input.Root) = 12);
      for Index in 1 .. Input.Length (Input.Root) loop
         Require (Ada.Strings.Fixed.Index (Allowed, "|" & Input.Name (Input.Root, Index) & "|") > 0);
      end loop;
      Require (Input.As_Integer (Value ("schema_version", D.Integer_Value)) = 1, "incompatible_contract");
      Require (Text ("kind") = "native-workflow-request-v1", "incompatible_contract");
      Require (Text ("action")'Length <= 16);
      Action := To_Unbounded_String (Text ("action"));
      Require (To_String (Action) in "inspect" | "plan" | "initialize", "incompatible_contract");
      Require (Text ("project_path")'Length in 2 .. 4_096);
      Root := To_Unbounded_String (Text ("project_path"));
      Require (Element (Root, 1) = '/');
      Require (Quality_Manager.Config.Normalize_Path (To_String (Root)) = To_String (Root));
      Require (Ada.Directories.Exists (To_String (Root))
               and then Ada.Directories.Kind (To_String (Root)) = Ada.Directories.Directory);
      Require (Text ("expected_state") in "unknown" | "missing" | "existing");
      Require (Text ("expected_project_identity")'Length <= 128);
      Require (Text ("operation_binding")'Length <= 64 and then Text ("templates_root")'Length <= 4_096);
      Require (Text ("generic_sha256")'Length <= 64 and then Text ("development_sha256")'Length <= 64
               and then Text ("expected_plan_sha256")'Length <= 64);
      if Flag ("allow_create") then
         Require (To_String (Action) = "initialize");
      end if;
   end Validate_Request;

   procedure Emit is
      Reply : D.Document;
      procedure Put (Name, Value : String) is
      begin
         Reply.Set_Member (Reply.Root, Name, Reply.New_String (Value));
      end Put;
   begin
      Reply.Set_Root (Reply.New_Object);
      Reply.Set_Member (Reply.Root, "schema_version", Reply.New_Integer (1));
      Put ("kind", "native-workflow-response-v1");
      Put ("sdk_revision", SDK_Revision);
      Put ("action", To_String (Action));
      Put ("project_path", To_String (Root));
      Put ("state", To_String (State));
      Put ("status", To_String (Status));
      Put ("project_identity", To_String (Identity));
      Put ("configuration_fingerprint", To_String (Configuration));
      Put ("plan_sha256", To_String (Plan_SHA));
      Reply.Set_Member (Reply.Root, "created_here", Reply.New_Boolean (Created));
      Put ("initialization_operation", To_String (Operation_Marker));
      Put ("initialization_plan", To_String (Plan_Marker));
      Put ("write_scope", "native_state_only");
      Ada.Text_IO.Put_Line (Jsonlib.Serializers.To_String (Reply));
      if To_String (Status) /= "success" then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (6));
      end if;
   end Emit;

   function Stored_Fact (Name : String) return String is
      Item : F.Fact;
      Result : E.Error_Info;
   begin
      F.Find (Store, Name, Item, Result);
      if Result.Code = E.Framework_Not_Found then return ""; end if;
      Require (E.Is_Ok (Result) and then (Length (Item.Value) = 0 or else Digest (To_String (Item.Value))),
               "partial_state");
      return To_String (Item.Value);
   end Stored_Fact;

   procedure Capture is
      Item : R.Item;
   begin
      Identity := To_Unbounded_String (S.Project_Id (Store));
      Require (Length (Identity) > 0, "partial_state");
      Model_Runner.Framework.Configuration_Records.Read (Store, Item, Code);
      Require (E.Is_Ok (Code), "partial_state");
      Configuration := To_Unbounded_String (C.Configuration_Fingerprint (Item));
      Operation_Marker := To_Unbounded_String (Stored_Fact (Operation_Fact));
      Plan_Marker := To_Unbounded_String (Stored_Fact (Plan_Fact));
   end Capture;

   procedure Check_Expected_Identity is
   begin
      Require (Text ("expected_project_identity") = ""
               or else Text ("expected_project_identity") = To_String (Identity), "identity_mismatch");
      if Text ("expected_state") = "existing" then
         Require (Text ("expected_project_identity") /= "", "missing_evidence");
      end if;
   end Check_Expected_Identity;

   procedure Inspect_Existing is
   begin
      S.Open_To_Read (Store, To_String (Root), Code);
      Require (E.Is_Ok (Code), "partial_state");
      Capture;
      Check_Expected_Identity;
      State := To_Unbounded_String ("existing");
      if To_String (Action) = "initialize" then
         Require (Flag ("allow_create"), "authorization_required");
         Require (Digest (Text ("operation_binding")) and then Digest (Text ("expected_plan_sha256")),
                  "missing_evidence");
         Require (To_String (Operation_Marker) = Text ("operation_binding")
                  and then To_String (Plan_Marker) = Text ("expected_plan_sha256"), "identity_mismatch");
         Plan_SHA := Plan_Marker;
         State := To_Unbounded_String ("adopted");
      else
         Require (Text ("expected_state") /= "missing", "identity_mismatch");
      end if;
      S.Close (Store);
      Status := To_Unbounded_String ("success");
   end Inspect_Existing;

   function Facts_Identity (Values : C.Value_Maps.Map) return String is
      Framed : Unbounded_String;
   begin
      for Position in Values.Iterate loop
         declare
            Name : constant String := C.Value_Maps.Key (Position);
            Value : constant String := C.Value_Maps.Element (Position);
         begin
            Append (Framed, Name'Length'Image & ":" & Name & Value'Length'Image & ":" & Value);
         end;
      end loop;
      return GNAT.SHA256.Digest (To_String (Framed));
   end Facts_Identity;

   procedure Prepare (Planned : out C.Plan) is
      Generic_Template, Development : T.Template;
      Registry : T.Registry;
      Composition : T.Composition;
      Given : C.Value_Maps.Map;
      Directory : constant String := Text ("templates_root");
      use I;
   begin
      Require (Digest (Text ("operation_binding")) and then Digest (Text ("generic_sha256"))
               and then Digest (Text ("development_sha256")), "missing_evidence");
      Require (Directory'Length > 1 and then Directory (Directory'First) = '/', "missing_evidence");
      Require (Quality_Manager.Config.Normalize_Path (Directory) = Directory, "missing_evidence");
      declare
         Generic_Text : constant String := Read (Directory & "/generic.template", 262_144);
         Development_Text : constant String := Read (Directory & "/standard-development.template", 262_144);
      begin
         Require (GNAT.SHA256.Digest (Generic_Text) = Text ("generic_sha256")
                  and then GNAT.SHA256.Digest (Development_Text) = Text ("development_sha256"), "missing_evidence");
         T.Parse (Generic_Text, Directory & "/generic.template", Generic_Template, Code);
         Require (E.Is_Ok (Code) and then T.Id (Generic_Template) = "generic", "incompatible_contract");
         T.Parse (Development_Text, Directory & "/standard-development.template", Development, Code);
         Require (E.Is_Ok (Code) and then T.Id (Development) = "standard-development", "incompatible_contract");
      end;
      T.Add (Registry, Generic_Template);
      T.Add (Registry, Development);
      T.Compose (Registry, "generic", Composition, Code);
      Require (E.Is_Ok (Code), "incompatible_contract");
      C.Prepare (Composition, To_String (Root), Given, Planned, Code);
      Require (E.Is_Ok (Code) and then Planned.Missing.Is_Empty, "owner_failure");
      Require (Planned.Files.Is_Empty and then Planned.Directories.Is_Empty, "incompatible_contract");
      Require (not Planned.Template_Facts.Contains (Operation_Fact)
               and then not Planned.Template_Facts.Contains (Plan_Fact)
               and then not Planned.Discovered_Facts.Contains (Operation_Fact)
               and then not Planned.Discovered_Facts.Contains (Plan_Fact), "incompatible_contract");
      Configuration := To_Unbounded_String (C.Configuration_Fingerprint (Planned.Configuration));
      Plan_SHA := To_Unbounded_String (Canonical_Digest
        ([Text_Value ("native-workflow-plan-v1"), Text_Value (SDK_Revision), Text_Value (To_String (Root)),
          Text_Value (Text ("operation_binding")), Text_Value (Text ("generic_sha256")),
          Text_Value (Text ("development_sha256")), Text_Value (R.Serialize (Planned.Configuration)),
          Text_Value (To_String (Planned.Project_Name)), Text_Value (Facts_Identity (Planned.Template_Facts)),
          Text_Value (Facts_Identity (Planned.Discovered_Facts)), Text_Value (Facts_Identity (Planned.Inputs))]));
   end Prepare;

   procedure Initialize_Missing is
      Planned : C.Plan;
      Done : C.Outcome;
      use Model_Runner.Framework.Consistency;
   begin
      Require (Text ("expected_state") /= "existing" and then Text ("expected_project_identity") = "",
               "identity_mismatch");
      if To_String (Action) = "inspect" then
         State := To_Unbounded_String ("missing");
         Status := To_Unbounded_String ("success");
         return;
      end if;
      Prepare (Planned);
      if To_String (Action) = "plan" then
         State := To_Unbounded_String ("planned");
         Status := To_Unbounded_String ("success");
         return;
      end if;
      Require (Flag ("allow_create"), "authorization_required");
      Require (Text ("expected_state") = "missing", "missing_evidence");
      Require (Digest (Text ("expected_plan_sha256")), "missing_evidence");
      Require (Text ("expected_plan_sha256") = To_String (Plan_SHA), "stale_plan");
      Planned.Template_Facts.Include (Operation_Fact, Text ("operation_binding"));
      Planned.Template_Facts.Include (Plan_Fact, To_String (Plan_SHA));
      C.Initialize (Store, To_String (Root), Planned, Done, Code);
      Require (E.Is_Ok (Code) and then S.Created_Here (Store), "owner_failure");
      Require (Length (Check (Store)) = 0, "owner_failure");
      Capture;
      Require (To_String (Operation_Marker) = Text ("operation_binding")
               and then To_String (Plan_Marker) = To_String (Plan_SHA), "owner_failure");
      Created := True;
      S.Close (Store);
      State := To_Unbounded_String ("initialized");
      Status := To_Unbounded_String ("success");
   end Initialize_Missing;
begin
   if Ada.Command_Line.Argument_Count /= 4 or else Ada.Command_Line.Argument (1) /= "--request"
     or else Ada.Command_Line.Argument (3) /= "--format" or else Ada.Command_Line.Argument (4) /= "json"
   then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (2));
      return;
   end if;
   Jsonlib.Parsers.Parse
     (Read (Ada.Command_Line.Argument (2), 65_536), Input, Error,
      (Max_Depth => 8, Max_Length => 65_536, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
   Require (not Jsonlib.Errors.Failed (Error));
   Validate_Request;
   if Ada.Directories.Exists (S.State_Root (To_String (Root))) then Inspect_Existing;
   else Initialize_Missing;
   end if;
   Emit;
exception
   when Refused =>
      S.Close (Store);
      State := To_Unbounded_String ("refused");
      Emit;
   when Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error | Ada.IO_Exceptions.End_Error
      | Ada.IO_Exceptions.Data_Error | Constraint_Error | D.Kind_Error =>
      S.Close (Store);
      Status := To_Unbounded_String ("owner_failure");
      State := To_Unbounded_String ("refused");
      Emit;
end QM_Native_Workflow_Control;
