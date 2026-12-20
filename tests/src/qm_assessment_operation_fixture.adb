with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Jsonlib.Documents; use Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Quality_Manager.Identities;
with Quality_Manager.Integrations.Quality.Operations;
with Quality_Manager.Results;

procedure QM_Assessment_Operation_Fixture (Handled : out Boolean) is
   package O renames Quality_Manager.Integrations.Quality.Operations;
   use type Quality_Manager.Results.Result_Kind;
   Action : Unbounded_String;
   Doc : Document;
   Root : Node := No_Node;
   Request : Document;
   Error : Jsonlib.Errors.Error_Info;
   Bound : O.Binding;
   Result : Quality_Manager.Results.Operation_Result;
   Found : Boolean := False;
   Failed : Boolean := False;
   State : constant String := "completed";

   function Option (Name : String) return String is
   begin
      for Index in 1 .. Ada.Command_Line.Argument_Count - 1 loop
         if Ada.Command_Line.Argument (Index) = Name then return Ada.Command_Line.Argument (Index + 1); end if;
      end loop;
      return "";
   end Option;

   function Read (Path : String) return String is
      File : Ada.Text_IO.File_Type;
      Value : Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (File) loop Append (Value, Ada.Text_IO.Get_Line (File)); end loop;
      Ada.Text_IO.Close (File);
      return To_String (Value);
   end Read;

   procedure Write (Path, Value : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Value);
      Ada.Text_IO.Close (File);
   end Write;

   procedure Put (Name, Value : String) is
   begin
      Doc.Insert (Root, Name, Doc.New_String (Value));
   end Put;

   procedure Envelope (Kind : String) is
   begin
      Root := Doc.New_Object;
      Doc.Set_Root (Root);
      Doc.Insert (Root, "schema_version", Doc.New_Integer (1));
      Put ("contract", "assessment-operation-v1");
      Put ("kind", Kind);
   end Envelope;

   procedure Failure (Code, Message : String; Exit_Code : Natural) is
   begin
      Failed := True;
      Envelope ("assessment-operation-error");
      Put ("command", To_String (Action));
      Put ("classification", "error");
      Put ("code", Code);
      Put ("message", Message);
      Ada.Text_IO.Put (Ada.Text_IO.Standard_Error, Jsonlib.Serializers.To_String (Doc));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Code));
   end Failure;

   procedure Capabilities is
      Commands : constant Node := Doc.New_Array;
      Names : constant array (Positive range 1 .. 6) of Unbounded_String :=
        [To_Unbounded_String ("capabilities"), To_Unbounded_String ("request"),
         To_Unbounded_String ("start"), To_Unbounded_String ("status"),
         To_Unbounded_String ("recover"), To_Unbounded_String ("cancel")];
   begin
      Envelope ("assessment-operation-capabilities");
      Put ("command", "capabilities");
      Put ("unsigned_64_encoding", "canonical-decimal-string");
      Doc.Insert (Root, "database_schema_version", Doc.New_Integer (8));
      Doc.Insert (Root, "maximum_lease_seconds", Doc.New_Integer (3_600));
      Doc.Insert (Root, "request_maximum_bytes", Doc.New_Integer (16_384));
      Doc.Insert (Root, "registered_source", Doc.New_Boolean (True));
      Doc.Insert (Root, "candidate_source", Doc.New_Boolean (False));
      for Name of Names
      loop Doc.Append (Commands, Doc.New_String (To_String (Name))); end loop;
      Doc.Insert (Root, "commands", Commands);
   end Capabilities;

   function Project_Path (Project : String) return String is
     (if Option ("--database") = "release-quality.db" or else
        Ada.Strings.Fixed.Index (Option ("--database"), "release-remediation") > 0
      then Ada.Directories.Current_Directory
      elsif Project = "9" then "/second" else "/project");

   procedure Bind_Request is
      Body_Node : Node;
      Project : constant String := Option ("--project");
      procedure Binding (Name, Value : String) is
      begin Doc.Insert (Body_Node, Name, Doc.New_String (Value)); end Binding;
   begin
      Envelope ("assessment-operation-request");
      Body_Node := Doc.New_Object;
      Doc.Insert (Root, "request", Body_Node);
      Doc.Insert (Body_Node, "version", Doc.New_Integer (1));
      Doc.Insert (Body_Node, "project_id", Doc.New_Integer (Long_Long_Integer'Value (Project)));
      Binding ("operation", Option ("--operation"));
      Binding ("attempt_identity", Option ("--attempt"));
      Binding ("database_identity", "123e4567-e89b-12d3-a456-426614174000");
      Binding ("project_path", Project_Path (Project));
      Binding ("scope", "registered");
      Binding ("scope_identity", "");
      Binding ("candidate_manifest_sha256", "");
      Binding ("source_fingerprint", (if Ada.Directories.Exists ("/tmp/qm-adapter-project-integrated")
                                     then "integrated-source" else "candidate-source"));
      Binding ("policy_fingerprint", "policy");
      Binding ("toolchain_fingerprint", "toolchain");
      Binding ("dependency_fingerprint", "dependencies");
      Binding ("profile_fingerprint", "profile");
   end Bind_Request;

   procedure Receipt (Operation : String) is
   begin
      Envelope ("assessment-operation");
      Put ("command", To_String (Action));
      Put ("operation", Operation);
      Doc.Insert (Root, "found", Doc.New_Boolean (Found));
      Put ("classification", (if Found then State else "absent"));
      if Found then
         Put ("request_sha256", O.Digest (Bound));
         Put ("state", State);
         Put ("fence", "1");
         Put ("worker", "");
         Put ("lease_expires_at_ms", "0");
         Doc.Insert (Root, "terminal", Doc.New_Boolean (True));
         declare
            Body_Node : constant Node := Request.Member (Request.Root, "request");
            Run : constant Long_Long_Integer :=
              (if Request.As_Integer (Request.Member (Body_Node, "project_id")) = 9 then 9
               elsif Request.As_String (Request.Member (Body_Node, "source_fingerprint")) = "integrated-source" then 4
               else 2);
         begin
            Doc.Insert (Root, "run_id", Doc.New_Integer (Run));
            Doc.Insert (Root, "request", Doc.Copy (Request, Body_Node));
         end;
      end if;
   end Receipt;

   procedure Handle_Operation is
      Caller : Unbounded_String := To_Unbounded_String (Option ("--operation"));
   begin
      if To_String (Action) = "start" then
         O.Decode_Request (Read (Option ("--request")), Bound, Result);
         if Result.Kind /= Quality_Manager.Results.Success then Failure ("invalid_request", "fixture input", 2); return;
         end if;
         Jsonlib.Parsers.Parse (O.Encoded (Bound), Request, Error);
         Caller := To_Unbounded_String (Request.As_String
           (Request.Member (Request.Member (Request.Root, "request"), "operation")));
      end if;
      declare
         Directory : constant String := "/tmp/qm-assessment-fixture-" & Quality_Manager.Identities.Canonical_Digest
           ([Quality_Manager.Identities.Text_Value (Option ("--database")),
             Quality_Manager.Identities.Text_Value (To_String (Caller))]);
         Path : constant String := Directory & "/request.json";
      begin
         Found := Ada.Directories.Exists (Path);
         if not Found and then To_String (Action) = "start" then
            if Ada.Directories.Exists ("qm_forbid_new_assessment.fixture") then
               Failure ("storage_error", "new assessment forbidden by fixture", 4); return;
            end if;
            Ada.Directories.Create_Path (Directory);
            Write (Path, O.Encoded (Bound));
            Write (Directory & "/allocations", "1");
            Found := True;
         end if;
         if Found then
            O.Decode_Request (Read (Path), Bound, Result);
            Jsonlib.Parsers.Parse (O.Encoded (Bound), Request, Error);
         elsif To_String (Action) = "recover" then Failure ("not_found", "fixture operation absent", 4); return;
         end if;
         if To_String (Action) = "start" and then Ada.Directories.Exists ("qm_operation_response_lost.fixture") then
            Ada.Text_IO.Put ("{"); return;
         end if;
         Receipt (To_String (Caller));
      end;
   end Handle_Operation;
begin
   Handled := False;
   for Index in 1 .. Ada.Command_Line.Argument_Count - 1 loop
      if Ada.Command_Line.Argument (Index) = "assessment-operation" then
         Action := To_Unbounded_String (Ada.Command_Line.Argument (Index + 1));
         Handled := True;
      end if;
   end loop;
   if not Handled then return; end if;
   if To_String (Action) in "start" | "recover" and then Ada.Directories.Exists ("qm_operation_delay.fixture") then
      delay 2.0;
   end if;
   if Ada.Directories.Exists ("qm_operation_reply.json") then
      declare
         Code : constant Integer := Integer'Value (Read ("qm_operation_exit.txt"));
      begin
         Ada.Text_IO.Put (Read ("qm_operation_reply.json"));
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Code));
         return;
      end;
   end if;
   if To_String (Action) in "status" | "start" | "recover"
     and then Ada.Directories.Exists ("qm_operation_busy.fixture")
   then Failure ("busy", "fixture lease is live", 3); return;
   end if;
   if To_String (Action) = "capabilities" then Capabilities;
   elsif To_String (Action) = "request" then
      if Ada.Directories.Exists ("qm_forbid_binding.fixture") then
         Failure ("storage_error", "rebinding forbidden by fixture", 4); return;
      end if;
      if Ada.Strings.Fixed.Index (Option ("--database"), "assessment-invalid") > 0
        or else Option ("--project") = "99"
      then Ada.Text_IO.Put ("{"); return;
      end if;
      Bind_Request;
   else Handle_Operation;
   end if;
   if not Failed and then Is_Present (Root) then Ada.Text_IO.Put (Jsonlib.Serializers.To_String (Doc)); end if;
end QM_Assessment_Operation_Fixture;
