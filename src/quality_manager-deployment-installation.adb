with Ada.Directories;
with Ada.Calendar;
with Ada.Characters.Conversions;
with Database.UUIDs;
with Ada.IO_Exceptions;
with Ada.Exceptions;
with GNAT.Source_Info;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with GNAT.SHA256;
with Hostkit.FS;
with Hostkit.Metadata;
with Hostkit.Process;
with Hostkit.Regular_Files;
with Hostkit.Private_Paths;
with Hostkit.Durability;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Quality_Manager.Deployment.Evidence;
with Quality_Manager.CLI;
with Quality_Manager.Identities;
with Quality_Manager.Journal;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Release_Policy;
with Quality_Manager.Storage;
with Quality_Manager.Results; use Quality_Manager.Results;

package body Quality_Manager.Deployment.Installation is
   package D renames Jsonlib.Documents;
   package M renames Hostkit.Metadata;
   package S renames Quality_Manager.Storage;
   use type D.Value_Kind;
   use type Hostkit.FS.Entry_Kind;
   use type M.Account_Id;
   use type M.Entry_Identity;
   use type GNAT.OS_Lib.File_Descriptor;
   use type Interfaces.Unsigned_64;
   use type Hostkit.Durability.Outcome;
   use type Hostkit.Private_Paths.Create_Outcome;
   Invalid_Input : exception;
   Maximum_Plan : constant := 16_384;

   procedure Require
     (Condition : Boolean; Detail : String := GNAT.Source_Info.Source_Location) is
   begin
      if not Condition then raise Invalid_Input with Detail; end if;
   end Require;

   function Ready (Value : Plan) return Boolean is (Value.Valid);
   function Fingerprint (Value : Plan) return String is
     (if Value.Valid then To_String (Value.Digest) else "");
   function Encode (Value : Plan) return String is
     (if Value.Valid then To_String (Value.Document) else "");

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
      when others =>  --  AQ: audited exception boundary
         if Descriptor /= GNAT.OS_Lib.Invalid_FD then GNAT.OS_Lib.Close (Descriptor); end if;
         raise;
   end File_Digest;

   function Member (Doc : D.Document; Name : String; Kind : D.Value_Kind) return D.Node is
      Node : D.Node;
   begin
      Require (Doc.Kind (Doc.Root) = D.Object_Value and then Doc.Has_Member (Doc.Root, Name));
      Node := Doc.Member (Doc.Root, Name);
      Require (Doc.Kind (Node) = Kind);
      return Node;
   end Member;

   function Text (Doc : D.Document; Name : String) return String is
      Value : constant String := Doc.As_String (Member (Doc, Name, D.String_Value));
   begin
      Require (Value'Length in 1 .. 4_096
               and then (for all C of Value => C >= ' ' and then C /= ASCII.DEL));
      return Value;
   end Text;

   function Number (Doc : D.Document; Name : String) return Interfaces.Unsigned_64 is
      Value : constant Long_Long_Integer := Doc.As_Integer (Member (Doc, Name, D.Integer_Value));
   begin
      Require (Value >= 0);
      return Interfaces.Unsigned_64 (Value);
   end Number;

   function Hash_Field (Doc : D.Document; Name : String) return String is
      Value : constant String := Text (Doc, Name);
   begin
      Require (Value'Length = 64 and then (for all C of Value => C in '0' .. '9' | 'a' .. 'f'));
      return Value;
   end Hash_Field;

   procedure Parse (Source : String; Doc : in out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Source, Doc, Error, (Max_Depth => 8, Max_Length => Maximum_Plan,
                             Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error) and then Doc.Kind (Doc.Root) = D.Object_Value);
   end Parse;

   function Safe_Path (Path : String) return Boolean is
     (Path'Length in 2 .. 4_096 and then Path (Path'First) = '/'
      and then Path (Path'Last) /= '/'
      and then (for all C of Path => C in '/' | '-' | '_' | '.' | 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9')
      and then Ada.Strings.Fixed.Index (Path, "//") = 0
      and then Ada.Strings.Fixed.Index (Path & "/", "/../") = 0
      and then Ada.Strings.Fixed.Index (Path & "/", "/./") = 0);

   procedure Existing_Path (Path : String; Directory : Boolean := False) is
   begin
      Require (Safe_Path (Path) and then Hostkit.FS.Canonical_Path (Path) = Path);
      Require (Hostkit.FS.Kind_Of (Path) =
                 (if Directory then Hostkit.FS.Directory_Entry else Hostkit.FS.Ordinary_File_Entry));
   end Existing_Path;

   procedure Read (Path : String; Doc : in out D.Document) is
   begin
      Existing_Path (Path);
      Parse (Quality_Manager.Release_Policy.Read_Regular_File (Path), Doc);
   end Read;

   procedure Set_Text (Doc : in out D.Document; Name, Value : String) is
   begin
      Doc.Set_Member (Doc.Root, Name, Doc.New_String (Value));
   end Set_Text;

   procedure Header (Doc : D.Document; Kind : String; Length : Natural) is
   begin
      Require (Doc.Length (Doc.Root) = Length and then Number (Doc, "schema_version") = 1
               and then Text (Doc, "kind") = Kind);
   end Header;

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

   procedure Validate_Policy (Path : String; Doc : in out D.Document) is
      Current : M.Account_Id;
   begin
      Read (Path, Doc);
      Protected_Parents (Path);
      Header (Doc, "deployment-installation-policy", 10);
      Require (not Doc.As_Boolean (Member (Doc, "activation", D.Boolean_Value)));
      Require (Number (Doc, "maximum_grant_seconds") in 1 .. 3_600);
      Existing_Path (Text (Doc, "root"), True);
      Require (not Within (Path, Text (Doc, "root")));
      Existing_Path (Text (Doc, "operator_public_key"));
      Protected_Parents (Text (Doc, "operator_public_key"));
      Require (not Within (Text (Doc, "operator_public_key"), Text (Doc, "root")));
      Require (File_Digest (Text (Doc, "operator_public_key")) = Hash_Field (Doc, "operator_public_key_sha256"));
      Require (Hostkit.Process.Current_User_Account (Current));
      declare
         Root_Status : constant M.Entry_Status := M.Entry_Status_Of (Text (Doc, "root"));
         Policy_Status : constant M.Entry_Status := M.Entry_Status_Of (Path);
         Key_Status : constant M.Entry_Status := M.Entry_Status_Of (Text (Doc, "operator_public_key"));
      begin
         Require (Root_Status.Available and then Root_Status.User_Id = Current
                  and then Root_Status.Mode / 16 mod 2 = 0 and then Root_Status.Mode mod 8 / 2 mod 2 = 0);
         Require (Policy_Status.Available and then Key_Status.Available
                  and then Policy_Status.User_Id = Current and then Key_Status.User_Id = Current
                  and then Policy_Status.Mode / 16 mod 2 = 0
                  and then Policy_Status.Mode mod 8 / 2 mod 2 = 0
                  and then Key_Status.Mode / 16 mod 2 = 0 and then Key_Status.Mode mod 8 / 2 mod 2 = 0);
      end;
   end Validate_Policy;

   use type Quality_Manager.Config.Project_Mode;

   function Service_Unit (Doc : D.Document) return String is
      Path : constant String := Text (Doc, "bundle_path");
      Root : constant String := Text (Doc, "root");
      Mode : constant String := Text (Doc, "mode");
      User_Service : constant Boolean := Mode in "user-daemon" | "user-timer";
      Daemon_Mode : constant Boolean := Mode in "daemon" | "user-daemon";
      Settings : Quality_Manager.Config.Settings;
      Status : Operation_Result;
      Read_Only_Inputs, Command_Options : Unbounded_String;
      Evidence_Inputs : D.Document;
      Error : Jsonlib.Errors.Error_Info;
   begin
      Require (File_Digest (Text (Doc, "config_path")) = Hash_Field (Doc, "config_sha256")
               and then File_Digest (Text (Doc, "evidence_path")) = Hash_Field (Doc, "evidence_sha256"));
      Quality_Manager.Config.Load_Production
        (Text (Doc, "config_path"), Text (Doc, "deployment_identity"), Settings, Status);
      Require (Status.Kind = Success and then Settings.Dry_Run);
      if Settings.Production.Global_Mode = Quality_Manager.Config.Supervised then
         Require (not Daemon_Mode and then Safe_Path (Text (Doc, "policy_path")));
         Command_Options := To_Unbounded_String
           (" --supervised " & GNAT.SHA256.Digest
              (Hash_Field (Doc, "config_sha256") & Hash_Field (Doc, "evidence_sha256")
               & Hash_Field (Doc, "policy_sha256"))
            & " --deployment-evidence " & Text (Doc, "evidence_path")
            & " --deployment-policy " & Text (Doc, "policy_path"));
         Append (Read_Only_Inputs, "BindReadOnlyPaths=" & Text (Doc, "policy_path") & ASCII.LF);
      end if;
      Jsonlib.Parsers.Parse
        (Quality_Manager.Release_Policy.Read_Regular_File (Text (Doc, "evidence_path")), Evidence_Inputs, Error,
         (Max_Depth => 8, Max_Length => 65_536, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error));
      declare
         Helper : constant String := Text (Evidence_Inputs, "improve_identity_helper");
      begin
         Require (Safe_Path (Helper));
         if not Within (Helper, Root) then Append (Read_Only_Inputs, "BindReadOnlyPaths=" & Helper & ASCII.LF); end if;
      end;
      Require (File_Digest (Text (Doc, "config_path")) = Hash_Field (Doc, "config_sha256")
               and then File_Digest (Text (Doc, "evidence_path")) = Hash_Field (Doc, "evidence_sha256"));
      --  PrivateTmp must retain the exact inspected inputs, including external temporary SDK tools.
      for Input of Quality_Manager.CLI.Argument_Vectors.Vector'
        ([To_String (Settings.Ada_Quality_Executable), To_String (Settings.Ada_Quality_Summary_Executable),
          To_String (Settings.Improve_Executable), To_String (Settings.Model_Runner_Executable),
          To_String (Settings.Model_Runner_Evidence_Executable), To_String (Settings.Quality_Policy),
          To_String (Settings.Improve_Config), To_String (Settings.Quality_Database),
          To_String (Settings.Improve_State)])
      loop
         Require (Safe_Path (Input));
         if not Within (Input, Root) then Append (Read_Only_Inputs, "BindReadOnlyPaths=" & Input & ASCII.LF); end if;
      end loop;
      return "# Renderer=quality-manager-systemd-service-v4" & ASCII.LF
        & "[Unit]" & ASCII.LF & "Description=Quality Manager inspected "
        & (if Length (Command_Options) > 0 then "supervised" else "observe") & " deployment" & ASCII.LF
        & "StartLimitIntervalSec=60" & ASCII.LF & "StartLimitBurst=3" & ASCII.LF
        & (if User_Service then "ConditionUser=" & Text (Doc, "user") & ASCII.LF
             & "ConditionUser=!root" & ASCII.LF & "ConditionGroup=" & Text (Doc, "group") & ASCII.LF
           else "ConditionUser=root" & ASCII.LF)
        & "[Service]" & ASCII.LF & "Type=" & (if Daemon_Mode then "simple" else "oneshot") & ASCII.LF
        & (if User_Service then "PrivateUsers=true" & ASCII.LF
           else "User=" & Text (Doc, "user") & ASCII.LF & "Group=" & Text (Doc, "group") & ASCII.LF)
        & "WorkingDirectory=" & Root & ASCII.LF
        & "ExecStartPre=" & Path & "/bin/quality-manager --config " & Path & "/config/production.json"
        & " doctor --deployment-evidence " & Text (Doc, "evidence_path") & " --format json" & ASCII.LF
        & "ExecStart=" & Path & "/bin/quality-manager --config " & Path & "/config/production.json "
        & (if Daemon_Mode then "daemon" else "maintenance") & To_String (Command_Options) & ASCII.LF
        & (if Daemon_Mode then "Restart=on-failure" & ASCII.LF & "RestartSec=5" & ASCII.LF else "")
        & "NoNewPrivileges=true" & ASCII.LF & "PrivateTmp=true" & ASCII.LF
        & "BindPaths=" & Root & ASCII.LF
        & "BindReadOnlyPaths=" & Text (Doc, "evidence_path") & ASCII.LF & To_String (Read_Only_Inputs)
        & "ProtectSystem=strict" & ASCII.LF & "ReadWritePaths=" & Root & ASCII.LF;
   end Service_Unit;

   function Timer_Unit return String is
     ("[Unit]" & ASCII.LF & "Description=Quality Manager maintenance schedule" & ASCII.LF
      & "[Timer]" & ASCII.LF & "OnBootSec=60" & ASCII.LF & "OnUnitActiveSec=300" & ASCII.LF
      & "Unit=quality-manager.service" & ASCII.LF & "Persistent=true" & ASCII.LF);

   procedure Validate_Account (Doc : D.Document) is
      Found_User, Found_Group : Boolean;
      Account : constant M.Account_Id := M.User_Id_For_Name (Text (Doc, "user"), Found_User);
      Group : constant M.Account_Id := M.Group_Id_For_Name (Text (Doc, "group"), Found_Group);
      User_Id, Primary_Group : M.Account_Id;
   begin
      Require (Found_User and then Found_Group and then Hostkit.Process.Current_User_Account (User_Id)
               and then Account = User_Id and then M.Group_Name_For_Id (Group) = Text (Doc, "group")
               and then M.Entry_Status_Of (Text (Doc, "root")).Group_Id = Group);
      if Text (Doc, "mode") in "user-daemon" | "user-timer" then
         Require (User_Id /= 0 and then Hostkit.Process.Current_Group_Account (Primary_Group)
                  and then Primary_Group = Group,
                  "user-service scope requires the current non-root account and primary group");
      end if;
      Require ((for all C of Text (Doc, "user") => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-')
               and then (for all C of Text (Doc, "group") => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-'));
   end Validate_Account;

   procedure Validate_Sources (Doc : D.Document) is
      Settings : Quality_Manager.Config.Settings;
      Status : Operation_Result;
      Request : D.Document;
   begin
      for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["config", "evidence", "request", "coordinator_source", "identity_helper_source"])
      loop
         declare
            Path_Name : constant String := (if Name in "coordinator_source" | "identity_helper_source"
                                           then Name else Name & "_path");
            Hash_Name : constant String := (if Name = "coordinator_source" then "coordinator_sha256"
                                           elsif Name = "identity_helper_source" then "identity_helper_sha256"
                                           else Name & "_sha256");
         begin
            Existing_Path (Text (Doc, Path_Name));
            Require (File_Digest (Text (Doc, Path_Name)) = Hash_Field (Doc, Hash_Name));
         end;
      end loop;
      Read (Text (Doc, "request_path"), Request);
      Header (Request, "deployment-installation-request", 9);
      for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["mode", "user", "group", "coordinator_source", "coordinator_sha256",
          "identity_helper_source", "identity_helper_sha256"])
      loop
         Require (Text (Doc, Name) = Text (Request, Name));
      end loop;
      Require (Hostkit.FS.Is_Executable (Text (Doc, "coordinator_source"))
               and then Hostkit.FS.Is_Executable (Text (Doc, "identity_helper_source")));
      Quality_Manager.Config.Load (Text (Doc, "config_path"), True, Settings, Result => Status);
      Require (Status.Kind = Success and then Settings.Production.Validated
               and then To_String (Settings.Production.Root) = Text (Doc, "root")
               and then To_String (Settings.Production.Deployment_Identity) = Text (Doc, "deployment_identity"));
      Require (To_String (Settings.Coordinator_Database) = Text (Doc, "coordinator_database"));
      if Settings.Production.Global_Mode = Quality_Manager.Config.Supervised then
         Require (Text (Doc, "mode") in "timer" | "user-timer");
      end if;
   end Validate_Sources;

   procedure Validate_Plan (Doc, Policy : D.Document; Policy_Path : String) is
      Root : constant String := Text (Doc, "root");
   begin
      Header (Doc, "deployment-installation-plan", 24);
      Require (Text (Doc, "deployment_identity") = Text (Policy, "deployment_identity")
               and then Text (Doc, "coordinator_identity") = Text (Policy, "coordinator_identity")
               and then Root = Text (Policy, "root") and then Text (Doc, "policy_path") = Policy_Path
               and then Hash_Field (Doc, "policy_sha256") = File_Digest (Policy_Path));
      Require (Text (Doc, "mode") in "daemon" | "timer" | "user-daemon" | "user-timer");
      Validate_Account (Doc);
      Require (Safe_Path (Text (Doc, "bundle_path")) and then
               Text (Doc, "bundle_path") = Root & "/releases/" & Hash_Field (Doc, "bundle_sha256"));
      Require (Hash_Field (Doc, "evidence_sha256") = Hash_Field (Policy, "evidence_sha256"));
      Require (Hash_Field (Doc, "inspection_sha256")'Length = 64);
      Validate_Sources (Doc);
   end Validate_Plan;

   function Bundle_Digest (Doc : D.Document) return String is
      Binding : Unbounded_String := To_Unbounded_String ("quality-manager-systemd-service-v4");
   begin
      for Name of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["deployment_identity", "root", "coordinator_identity", "coordinator_database", "config_path",
          "config_sha256", "evidence_path", "evidence_sha256", "request_path", "request_sha256",
          "policy_path", "policy_sha256", "mode", "user", "group", "coordinator_source", "coordinator_sha256",
          "identity_helper_source", "identity_helper_sha256"])
      loop
         declare
            Part : constant String := Text (Doc, Name);
         begin
            Append (Binding, Part'Length'Image & ":" & Part);
         end;
      end loop;
      return GNAT.SHA256.Digest (To_String (Binding));
   end Bundle_Digest;

   procedure Prepare
     (Config_Path, Evidence_Path, Request_Path, Policy_Path : String;
      Value : out Plan; Result : out Operation_Result) is separate;
   procedure Load
     (Plan_Path, Policy_Path : String; Value : out Plan; Result : out Operation_Result) is separate;
   procedure Apply
     (Value : Plan; Authorization_Path : String; Now : Interfaces.Unsigned_64;
      Result : out Operation_Result;
      Cancelled : Quality_Manager.Integrations.Processes.Cancellation_Check := null) is separate;
end Quality_Manager.Deployment.Installation;
