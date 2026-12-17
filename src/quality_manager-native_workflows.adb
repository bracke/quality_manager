with Ada.Calendar;
with Ada.Characters.Conversions;
with Ada.Directories;
with Ada.Exceptions;
with Ada.IO_Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Database.UUIDs;
with GNAT.OS_Lib;
with GNAT.SHA256;
with Hostkit.FS;
with Hostkit.Metadata;
with Hostkit.Process;
with Hostkit.Regular_Files;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Quality_Manager.Config;
with Quality_Manager.CLI;
with Quality_Manager.Identities;
with Quality_Manager.Journal;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Release_Policy;
with Quality_Manager.Results; use Quality_Manager.Results;
with Quality_Manager.Storage;

package body Quality_Manager.Native_Workflows is
   package D renames Jsonlib.Documents;
   package S renames Quality_Manager.Storage;
   package P renames Quality_Manager.Integrations.Processes;
   package M renames Hostkit.Metadata;
   use type D.Value_Kind;
   use type Hostkit.FS.Entry_Kind;
   use type GNAT.OS_Lib.File_Descriptor;
   use type M.Account_Id;
   use type Interfaces.Unsigned_64;
   Invalid_Input : exception;
   Invocation_Interrupted : exception;
   Maximum_Plan : constant := 131_072;
   SDK_Revision : constant String := "5d6137576611350327a96837c9630f16f87ffe1b";

   procedure Require (Condition : Boolean) is
   begin
      if not Condition then raise Invalid_Input; end if;
   end Require;

   function Ready (Value : Plan) return Boolean is (Value.Valid);
   function Encode (Value : Plan) return String is
     (if Ready (Value) then To_String (Value.Document) else "");
   function Fingerprint (Value : Plan) return String is
     (if Ready (Value) then To_String (Value.Digest) else "");

   function File_Digest (Path : String) return String is
      Descriptor : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Supported : Boolean;
      Buffer : String (1 .. 65_536);
      Count : Integer;
      Total : Long_Long_Integer := 0;
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
   begin
      Descriptor := Hostkit.Regular_Files.Open_Read (Path, False, Supported);
      Require (Supported and then Descriptor /= GNAT.OS_Lib.Invalid_FD);
      loop
         Count := GNAT.OS_Lib.Read (Descriptor, Buffer'Address, Buffer'Length);
         Require (Count >= 0);
         exit when Count = 0;
         Total := Total + Long_Long_Integer (Count);
         Require (Total <= 1_073_741_824);
         GNAT.SHA256.Update (Hash, Buffer (1 .. Count));
      end loop;
      GNAT.OS_Lib.Close (Descriptor);
      return GNAT.SHA256.Digest (Hash);
   exception
      when Invalid_Input | Ada.IO_Exceptions.Data_Error | Ada.IO_Exceptions.Use_Error | Constraint_Error =>
         if Descriptor /= GNAT.OS_Lib.Invalid_FD then GNAT.OS_Lib.Close (Descriptor); end if;
         raise;
   end File_Digest;

   function Member (Doc : D.Document; Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Doc.Member (Doc.Root, Name);
   begin
      Require (D.Is_Present (Node) and then Doc.Kind (Node) = Kind);
      return Node;
   end Member;

   function Text (Doc : D.Document; Name : String) return String is
     (Doc.As_String (Member (Doc, Name, D.String_Value)));
   function Flag (Doc : D.Document; Name : String) return Boolean is
     (Doc.As_Boolean (Member (Doc, Name, D.Boolean_Value)));
   function Number (Doc : D.Document; Name : String) return Interfaces.Unsigned_64 is
      Item : constant Long_Long_Integer := Doc.As_Integer (Member (Doc, Name, D.Integer_Value));
   begin
      Require (Item >= 0);
      return Interfaces.Unsigned_64 (Item);
   end Number;

   function Digest (Value : String) return Boolean is
     (Value'Length = 64 and then (for all C of Value => C in '0' .. '9' | 'a' .. 'f'));

   procedure Text (Doc : in out D.Document; Name, Value : String) is
   begin
      Doc.Set_Member (Doc.Root, Name, Doc.New_String (Value));
   end Text;

   procedure Header (Doc : D.Document; Kind : String; Count : Natural) is
   begin
      Require (Doc.Kind (Doc.Root) = D.Object_Value and then Doc.Length (Doc.Root) = Count
               and then Number (Doc, "schema_version") = 1 and then Text (Doc, "kind") = Kind);
   end Header;

   procedure Start (Doc : in out D.Document; Kind : String) is
   begin
      Doc.Set_Root (Doc.New_Object);
      Doc.Set_Member (Doc.Root, "schema_version", Doc.New_Integer (1));
      Text (Doc, "kind", Kind);
   end Start;

   procedure Parse (Source : String; Doc : in out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Source, Doc, Error, (Max_Depth => 8, Max_Length => Maximum_Plan,
                             Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error) and then Doc.Kind (Doc.Root) = D.Object_Value);
   end Parse;

   procedure Existing (Path : String; Directory : Boolean := False) is
   begin
      Require (Path'Length in 2 .. 4_096 and then Path (Path'First) = '/'
               and then Quality_Manager.Config.Normalize_Path (Path) = Path
               and then Hostkit.FS.Canonical_Path (Path) = Path and then not Hostkit.FS.Is_Link (Path));
      Require (Hostkit.FS.Kind_Of (Path) =
                 (if Directory then Hostkit.FS.Directory_Entry else Hostkit.FS.Ordinary_File_Entry));
   end Existing;

   procedure Read (Path : String; Doc : in out D.Document) is
   begin
      Existing (Path);
      Parse (Quality_Manager.Release_Policy.Read_Regular_File (Path), Doc);
   end Read;

   function Within (Path, Root : String) return Boolean is
     (Path = Root or else (Path'Length > Root'Length and then Path (Path'First .. Root'Length) = Root
                           and then Path (Root'Length + 1) = '/'));

   procedure Protected_Parents (Path : String) is
      Parent : Unbounded_String := To_Unbounded_String (Ada.Directories.Containing_Directory (Path));
      Current : M.Account_Id;
      System_Root : constant M.Entry_Status := M.Entry_Status_Of ("/");
   begin
      Require (System_Root.Available and then Hostkit.Process.Current_User_Account (Current));
      loop
         declare
            Status : constant M.Entry_Status := M.Entry_Status_Of (To_String (Parent));
         begin
            Require (Status.Available and then not Hostkit.FS.Is_Link (To_String (Parent))
                     and then (Status.User_Id = Current or else Status.User_Id = System_Root.User_Id));
            Require ((Status.Mode / 16 mod 2 = 0 and then Status.Mode / 2 mod 2 = 0)
                     or else (Status.User_Id = System_Root.User_Id and then Status.Mode / 512 mod 2 = 1));
         end;
         exit when To_String (Parent) = "/";
         Parent := To_Unbounded_String (Ada.Directories.Containing_Directory (To_String (Parent)));
      end loop;
   end Protected_Parents;

   procedure Protected_File (Path : String) is
      Current : M.Account_Id;
      Status : constant M.Entry_Status := M.Entry_Status_Of (Path);
   begin
      Existing (Path);
      Protected_Parents (Path);
      Require (Status.Available and then Hostkit.Process.Current_User_Account (Current)
               and then Status.User_Id = Current and then Status.Mode / 16 mod 2 = 0
               and then Status.Mode / 2 mod 2 = 0);
   end Protected_File;

   procedure Validate_Policy (Path : String; Policy : in out D.Document) is
   begin
      Protected_File (Path);
      Read (Path, Policy);
      Header (Policy, "native-workflow-policy", 15);
      Require (not Flag (Policy, "activation") and then Number (Policy, "maximum_grant_seconds") in 1 .. 3_600
               and then Text (Policy, "sdk_revision") = SDK_Revision);
      Existing (Text (Policy, "project_path"), True);
      Require (not Within (Path, Text (Policy, "project_path")));
      Protected_File (Text (Policy, "operator_public_key"));
      Require (not Within (Text (Policy, "operator_public_key"), Text (Policy, "project_path")));
      for Name of Quality_Manager.CLI.Argument_Vectors.Vector' (["helper", "operator_public_key"]) loop
         declare
            File_Name : constant String := (if Name = "helper" then "helper_path" else Name);
         begin
            Existing (Text (Policy, File_Name));
            Require (Digest (Text (Policy, Name & "_sha256"))
                     and then File_Digest (Text (Policy, File_Name)) = Text (Policy, Name & "_sha256"));
         end;
      end loop;
      Existing (Text (Policy, "templates_root"), True);
      for Name of Quality_Manager.CLI.Argument_Vectors.Vector' (["generic", "development"]) loop
         declare
            File_Name : constant String := Text (Policy, "templates_root") & "/"
              & (if Name = "generic" then "generic.template" else "standard-development.template");
         begin
            Existing (File_Name);
            Require (Digest (Text (Policy, Name & "_sha256"))
                     and then File_Digest (File_Name) = Text (Policy, Name & "_sha256"));
         end;
      end loop;
      Existing (Text (Policy, "coordinator_database"));
      Require (Text (Policy, "coordinator_identity")'Length in 1 .. 128);
   end Validate_Policy;

   procedure Invoke
     (Policy, Request : D.Document; Reply : in out D.Document;
      Cancelled : P.Cancellation_Check := null) is
      Token : constant String := Ada.Characters.Conversions.To_String
        (Database.UUIDs.UUID_To_String (Database.UUIDs.Generate_UUID));
      Path : constant String := "/tmp/qm-native-workflow-" & Token & ".json";
      Bytes : constant String := Jsonlib.Serializers.To_String (Request);
      File : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Process : P.Request;
      Outcome : P.Execution_Result;
      Removed : Boolean;
      pragma Unreferenced (Removed);
   begin
      Require (Bytes'Length <= 65_536);
      File := Hostkit.Regular_Files.Create_New (Path, 8#600#);
      Require (File /= GNAT.OS_Lib.Invalid_FD);
      Require (GNAT.OS_Lib.Write (File, Bytes'Address, Bytes'Length) = Bytes'Length);
      GNAT.OS_Lib.Close (File);
      File := GNAT.OS_Lib.Invalid_FD;
      Process.Executable := To_Unbounded_String (Text (Policy, "helper_path"));
      Process.Working_Directory := To_Unbounded_String ("/tmp");
      Process.Arguments := [To_Unbounded_String ("--request"), To_Unbounded_String (Path),
                            To_Unbounded_String ("--format"), To_Unbounded_String ("json")];
      Process.Timeout_Seconds := 45;
      Process.Output_Limit := 65_536;
      Process.Cancelled := Cancelled;
      P.Execute (Process, Outcome);
      Removed := Hostkit.FS.Delete_File (Path);
      if Outcome.Cancelled then raise Invocation_Interrupted; end if;
      Require (Outcome.Started and then not Outcome.Timed_Out and then not Outcome.Cancelled
               and then not Outcome.Output_Exceeded and then Outcome.Exit_Status = 0);
      Parse (To_String (Outcome.Standard_Output), Reply);
      Header (Reply, "native-workflow-response-v1", 14);
      Require (Text (Reply, "sdk_revision") = SDK_Revision and then Text (Reply, "status") = "success"
               and then Text (Reply, "project_path") = Text (Request, "project_path")
               and then Text (Reply, "action") = Text (Request, "action")
               and then Text (Reply, "write_scope") = "native_state_only");
      Require (File_Digest (Text (Policy, "helper_path")) = Text (Policy, "helper_sha256"));
   exception
      when Invalid_Input | Invocation_Interrupted | Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error
         | Ada.IO_Exceptions.Data_Error | Constraint_Error =>
         if File /= GNAT.OS_Lib.Invalid_FD then GNAT.OS_Lib.Close (File); end if;
         Removed := Hostkit.FS.Delete_File (Path);
         raise;
   end Invoke;

   procedure Check_Observed_State (Native, Observed : D.Document) is
   begin
      if Text (Observed, "state") = "planned" then
         Require (Text (Native, "expected_state") = "missing"
                  and then Text (Native, "action") = "plan"
                  and then Text (Native, "expected_project_identity") = ""
                  and then Digest (Text (Observed, "plan_sha256")));
      else
         Require (Text (Native, "expected_state") = "existing"
                  and then Text (Native, "action") = "inspect"
                  and then Text (Observed, "project_identity")'Length > 0
                  and then Text (Native, "expected_project_identity") = Text (Observed, "project_identity"));
      end if;
   end Check_Observed_State;

   procedure Check_Intent (Doc, Policy, Request, Native, Observed : D.Document) is
   begin
      Require (Text (Request, "project_path") = Text (Policy, "project_path")
               and then Text (Native, "project_path") = Text (Request, "project_path")
               and then Text (Observed, "project_path") = Text (Request, "project_path")
               and then Text (Native, "expected_project_identity") = Text (Request, "expected_project_identity")
               and then Text (Observed, "sdk_revision") = SDK_Revision
               and then Text (Observed, "status") = "success"
               and then Text (Observed, "state") in "existing" | "planned");
      for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["templates_root", "generic_sha256", "development_sha256"])
      loop
         Require (Text (Native, Name) = Text (Policy, Name));
      end loop;
      Require (not Flag (Native, "allow_create") and then Text (Native, "expected_plan_sha256") = ""
               and then Text (Native, "operation_binding") = Quality_Manager.Identities.Canonical_Digest
                 ([Quality_Manager.Identities.Text_Value ("native-workflow-initialization-v1"),
                   Quality_Manager.Identities.Text_Value (Text (Doc, "request_sha256")),
                   Quality_Manager.Identities.Text_Value (Text (Doc, "policy_sha256"))]));
      Check_Observed_State (Native, Observed);
   end Check_Intent;

   procedure Decode
     (Doc : D.Document; Policy_Path : String; Policy, Request, Native, Observed : in out D.Document) is
   begin
      Header (Doc, "native-workflow-plan", 9);
      Require (Text (Doc, "policy_path") = Policy_Path);
      Validate_Policy (Policy_Path, Policy);
      Require (File_Digest (Policy_Path) = Text (Doc, "policy_sha256")
               and then File_Digest (Text (Doc, "request_path")) = Text (Doc, "request_sha256"));
      Parse (Text (Doc, "request_json"), Request);
      Parse (Text (Doc, "native_request_json"), Native);
      Parse (Text (Doc, "observation_json"), Observed);
      declare
         Original : D.Document;
      begin
         Read (Text (Doc, "request_path"), Original);
         Require (Jsonlib.Serializers.To_String (Original) = Text (Doc, "request_json"));
      end;
      Header (Request, "native-workflow-project-request", 4);
      Header (Native, "native-workflow-request-v1", 12);
      Header (Observed, "native-workflow-response-v1", 14);
      Check_Intent (Doc, Policy, Request, Native, Observed);
   end Decode;

   procedure Prepare
     (Request_Path, Policy_Path : String; Value : out Plan; Result : out Operation_Result) is separate;
   procedure Load
     (Plan_Path, Policy_Path : String; Value : out Plan; Result : out Operation_Result) is separate;
   procedure Apply
     (Value : Plan; Authorization_Path : String; Now : Interfaces.Unsigned_64;
      Result : out Operation_Result; Cancelled : P.Cancellation_Check := null) is separate;
end Quality_Manager.Native_Workflows;
