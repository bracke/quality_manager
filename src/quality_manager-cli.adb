with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Quality_Manager.Results; use Quality_Manager.Results;

package body Quality_Manager.CLI is
   Default_Config : constant String := "config/quality-manager.toml";

   type Command_Entry is record
      Name    : Unbounded_String;
      Command : Command_Kind;
   end record;

   Command_Entries : constant array (Positive range <>) of Command_Entry :=
     [(To_Unbounded_String ("help"), Help_Command),
      (To_Unbounded_String ("version"), Version_Command),
      (To_Unbounded_String ("doctor"), Doctor_Command),
      (To_Unbounded_String ("deployment-plan"), Deployment_Plan_Command),
      (To_Unbounded_String ("deployment-apply"), Deployment_Apply_Command),
      (To_Unbounded_String ("maintenance"), Maintenance_Command),
      (To_Unbounded_String ("daemon"), Daemon_Command),
      (To_Unbounded_String ("status"), Status_Command),
      (To_Unbounded_String ("queue"), Queue_Command),
      (To_Unbounded_String ("approvals"), Approvals_Command),
      (To_Unbounded_String ("history"), History_Command),
      (To_Unbounded_String ("events"), Events_Command),
      (To_Unbounded_String ("recover"), Recover_Command),
      (To_Unbounded_String ("reconcile-assessment"), Reconcile_Assessment_Command),
      (To_Unbounded_String ("campaign-create"), Campaign_Create_Command),
      (To_Unbounded_String ("campaign-start"), Campaign_Start_Command),
      (To_Unbounded_String ("campaign-pause"), Campaign_Pause_Command),
      (To_Unbounded_String ("campaign-resume"), Campaign_Resume_Command),
      (To_Unbounded_String ("campaign-reconcile"), Campaign_Reconcile_Command),
      (To_Unbounded_String ("release-create"), Release_Create_Command),
      (To_Unbounded_String ("release-qualify"), Release_Qualify_Command),
      (To_Unbounded_String ("release-retry"), Release_Retry_Command),
      (To_Unbounded_String ("release-export"), Release_Export_Command),
      (To_Unbounded_String ("release-keygen"), Release_Keygen_Command),
      (To_Unbounded_String ("release-sign"), Release_Sign_Command),
      (To_Unbounded_String ("release-verify"), Release_Verify_Command),
      (To_Unbounded_String ("release-sbom"), Release_SBOM_Command),
      (To_Unbounded_String ("approve"), Approve_Command),
      (To_Unbounded_String ("reject"), Reject_Command),
      (To_Unbounded_String ("authorize-integration"), Authorize_Integration_Command),
      (To_Unbounded_String ("authorize-recovery"), Authorize_Recovery_Command)];

   function Command_For
     (Name : String; Command : out Command_Kind) return Boolean is
   begin
      for Candidate of Command_Entries loop
         if Name = To_String (Candidate.Name) then
            Command := Candidate.Command;
            return True;
         end if;
      end loop;
      Command := Help_Command;
      return False;
   end Command_For;

   function Usage return String is
     ("Usage: quality-manager [--config PATH] [--format terminal|json|markdown] COMMAND"
      & ASCII.LF & ASCII.LF
      & "Commands:" & ASCII.LF
      & "  doctor [--deployment-evidence PATH] validate the read-only deployment" & ASCII.LF
      & "  deployment-plan --config PATH --deployment-evidence PATH" & ASCII.LF
      & "            --deployment-request PATH --deployment-policy PATH --format json" & ASCII.LF
      & "  deployment-apply --deployment-plan PATH --deployment-policy PATH" & ASCII.LF
      & "            --deployment-authority PATH --format json" & ASCII.LF
      & "  maintenance [--project ID|PATH] [--dry-run]" & ASCII.LF
      & "            run one durable maintenance coordination cycle" & ASCII.LF
      & "  maintenance --supervised SHA256 --deployment-policy PATH --deployment-evidence PATH" & ASCII.LF
      & "  daemon [--once] [--project ID|PATH] [--dry-run]" & ASCII.LF
      & "            continuously schedule maintenance work" & ASCII.LF
      & "  status | queue | approvals | history | events | recover" & ASCII.LF
      & "            inspect durable coordinator state" & ASCII.LF
      & "  reconcile-assessment OPERATION RUN" & ASCII.LF
      & "            adopt a confirmed assessment after interrupted invocation" & ASCII.LF
      & "  campaign-create DEFINITION" & ASCII.LF
      & "  campaign-start|campaign-pause|campaign-resume|campaign-reconcile ID" & ASCII.LF
      & "  release-create PROJECT PROFILE" & ASCII.LF
      & "  release-qualify ID" & ASCII.LF
      & "  release-retry ID AUTHORIZATION-TOKEN" & ASCII.LF
      & "  release-export ID OUTPUT" & ASCII.LF
      & "  release-keygen PRIVATE_KEY PUBLIC_KEY" & ASCII.LF
      & "  release-sign ARTIFACT PRIVATE_KEY" & ASCII.LF
      & "  release-verify ARTIFACT PUBLIC_KEY" & ASCII.LF
      & "  release-sbom PINNED_MANIFEST OUTPUT" & ASCII.LF
      & "  approve RECORD | reject RECORD" & ASCII.LF
      & "            apply an exact, versioned authorization record" & ASCII.LF
      & "  authorize-integration --database STORE --request FILE --format json" & ASCII.LF
      & "  authorize-recovery --database STORE --request FILE --format json" & ASCII.LF
      & "            recheck already prepared independent integration authority" & ASCII.LF
      & "  resources show (see resources --help)" & ASCII.LF
      & "  notifications list|show|acknowledge (see notifications --help)" & ASCII.LF
      & "  dependencies refresh|show|graph|impact|verify (see dependencies --help)" & ASCII.LF
      & "  help      show this help" & ASCII.LF
      & "  version   show the application version");

   procedure Parse
     (Arguments : Argument_Vectors.Vector;
      Item      : out Options;
      Result    : out Operation_Result) is
      Seen_Command : Boolean := False;
      Seen_Config  : Boolean := False;
      Seen_Format  : Boolean := False;
      Seen_Project : Boolean := False;
      Value_Count  : Natural := 0;
      Index        : Positive := Arguments.First_Index;

      procedure Fail (Message, Code : String) is
      begin
         Result := Make_Result (Invalid_Request, Message, Code);
      end Fail;

      procedure Set_Command (Command : Command_Kind) is
      begin
         if Seen_Command then
            Fail ("more than one command was supplied", "qm.cli.duplicate-command");
         else
            Item.Command := Command;
            Seen_Command := True;
         end if;
      end Set_Command;

      procedure Add_Value (Value : String) is
      begin
         if not Seen_Command then
            Fail ("a command must precede its operands", "qm.cli.operand-before-command");
         elsif Value_Count = 0 then
            Item.Primary_Value := To_Unbounded_String (Value);
            Value_Count := 1;
         elsif Value_Count = 1 then
            Item.Secondary_Value := To_Unbounded_String (Value);
            Value_Count := 2;
         else
            Fail ("too many command operands", "qm.cli.too-many-operands");
         end if;
      end Add_Value;

      procedure Set_Format (Value : String) is
      begin
         if Seen_Format then
            Fail ("--format may be supplied only once", "qm.cli.duplicate-option");
         elsif Value = "terminal" then
            Item.Format := Terminal_Output;
            Seen_Format := True;
         elsif Value = "json" then
            Item.Format := JSON_Output;
            Seen_Format := True;
         elsif Value = "markdown" then
            Item.Format := Markdown_Output;
            Seen_Format := True;
         else
            Fail ("unsupported output format: " & Value, "qm.cli.invalid-format");
         end if;
      end Set_Format;

      procedure Set_Config (Value : String) is
      begin
         if Seen_Config then
            Fail ("--config may be supplied only once", "qm.cli.duplicate-option");
         elsif Value'Length = 0 then
            Fail ("--config requires a path", "qm.cli.missing-value");
         else
            Item.Config_Path := To_Unbounded_String (Value);
            Item.Config_Explicit := True;
            Seen_Config := True;
         end if;
      end Set_Config;

      procedure Set_Project (Value : String) is
      begin
         if Seen_Project then
            Fail ("--project may be supplied only once", "qm.cli.duplicate-option");
         elsif Value'Length = 0 then
            Fail ("--project requires a selector", "qm.cli.missing-value");
         else
            Item.Project_Selector := To_Unbounded_String (Value);
            Seen_Project := True;
         end if;
      end Set_Project;

      function Starts_With (Value, Prefix : String) return Boolean is
      begin
         return Value'Length >= Prefix'Length
           and then Value (Value'First .. Value'First + Prefix'Length - 1) = Prefix;
      end Starts_With;

      procedure Set_Authority_Path (Argument, Value : String) is
         Existing : constant Unbounded_String :=
           (if Argument = "--database" then Item.Database_Path
            elsif Argument = "--deployment-evidence" then Item.Deployment_Evidence else Item.Request_Path);
      begin
         if Length (Existing) > 0 then
            Fail (Argument & " may be supplied only once", "qm.cli.duplicate-option");
         elsif Value'Length not in 1 .. 4_096 or else Value (Value'First) /= '/'
           or else (for some Byte of Value => Byte < ' ' or else Byte = ASCII.DEL)
         then
            Fail (Argument & " requires an absolute path", "qm.cli.invalid-path");
         elsif Argument = "--database" then Item.Database_Path := To_Unbounded_String (Value);
         elsif Argument = "--deployment-evidence" then Item.Deployment_Evidence := To_Unbounded_String (Value);
         else Item.Request_Path := To_Unbounded_String (Value);
         end if;
      end Set_Authority_Path;

      procedure Set_Deployment_Path (Argument, Value : String) is
         Existing : constant Unbounded_String :=
           (if Argument = "--deployment-request" then Item.Deployment_Request
            elsif Argument = "--deployment-policy" then Item.Deployment_Policy
            elsif Argument = "--deployment-plan" then Item.Deployment_Plan else Item.Deployment_Authority);
      begin
         if Length (Existing) > 0 then
            Fail (Argument & " may be supplied only once", "qm.cli.duplicate-option");
         elsif Value'Length not in 1 .. 4_096 or else Value (Value'First) /= '/'
           or else (for some Byte of Value => Byte < ' ' or else Byte = ASCII.DEL)
         then
            Fail (Argument & " requires an absolute path", "qm.cli.invalid-path");
         elsif Argument = "--deployment-request" then Item.Deployment_Request := To_Unbounded_String (Value);
         elsif Argument = "--deployment-policy" then Item.Deployment_Policy := To_Unbounded_String (Value);
         elsif Argument = "--deployment-plan" then Item.Deployment_Plan := To_Unbounded_String (Value);
         else Item.Deployment_Authority := To_Unbounded_String (Value);
         end if;
      end Set_Deployment_Path;

      procedure Process_Value_Option
        (Argument : String;
         Position : in out Positive) is
      begin
         if Argument = "--config" then
            if Position = Arguments.Last_Index then
               Fail ("--config requires a path", "qm.cli.missing-value");
            else
               Position := Position + 1;
               Set_Config (Arguments (Position));
            end if;
         elsif Argument'Length > 9 and then Argument (Argument'First .. Argument'First + 8) = "--config=" then
            Set_Config (Argument (Argument'First + 9 .. Argument'Last));
         elsif Argument = "--format" then
            if Position = Arguments.Last_Index then
               Fail ("--format requires a value", "qm.cli.missing-value");
            else
               Position := Position + 1;
               Set_Format (Arguments (Position));
            end if;
         elsif Argument'Length > 9 and then Argument (Argument'First .. Argument'First + 8) = "--format=" then
            Set_Format (Argument (Argument'First + 9 .. Argument'Last));
         elsif Argument in "--database" | "--request" | "--deployment-evidence"
           | "--deployment-request" | "--deployment-policy" | "--deployment-plan" | "--deployment-authority"
         then
            if Position = Arguments.Last_Index then
               Fail (Argument & " requires an absolute path", "qm.cli.missing-value");
            else
               Position := Position + 1;
               if Argument in "--deployment-request" | "--deployment-policy" | "--deployment-plan"
                 | "--deployment-authority"
               then Set_Deployment_Path (Argument, Arguments (Position));
               else Set_Authority_Path (Argument, Arguments (Position));
               end if;
            end if;
         elsif Argument = "--supervised" then
            if Position = Arguments.Last_Index or else Length (Item.Supervision) > 0 then
               Fail ("one supervised input digest required", "qm.cli.supervision");
            else
               Position := Position + 1;
               Item.Supervision := To_Unbounded_String (Arguments (Position));
               if Length (Item.Supervision) /= 64 or else
                 (for some Ch of To_String (Item.Supervision) => Ch not in 'a' .. 'f' | '0' .. '9')
               then
                  Fail ("invalid supervised input digest", "qm.cli.supervision");
               end if;
            end if;
         elsif Argument = "--project" then
            if Position = Arguments.Last_Index then
               Fail ("--project requires a selector", "qm.cli.missing-value");
            else
               Position := Position + 1;
               Set_Project (Arguments (Position));
            end if;
         else
            Fail ("unknown argument: " & Argument, "qm.cli.unknown-argument");
         end if;
      end Process_Value_Option;

      procedure Process_Flag_Option (Argument : String) is
      begin
         if Argument = "--dry-run" then
            Item.Dry_Run := True;
         elsif Argument = "--once" then
            Item.Once := True;
         elsif Argument = "--help" or else Argument = "-h" then
            Set_Command (Help_Command);
         elsif Argument = "--version" then
            Set_Command (Version_Command);
         else
            Fail ("unknown argument: " & Argument, "qm.cli.unknown-argument");
         end if;
      end Process_Flag_Option;

      procedure Process_Option
        (Argument : String;
         Position : in out Positive) is
      begin
         if Argument = "--config" or else Starts_With (Argument, "--config=") then
            Process_Value_Option (Argument, Position);
         elsif Argument = "--format" or else Starts_With (Argument, "--format=") then
            Process_Value_Option (Argument, Position);
         elsif Argument in "--supervised" | "--project" | "--database" | "--request" | "--deployment-evidence"
           | "--deployment-request" | "--deployment-policy" | "--deployment-plan" | "--deployment-authority"
         then
            Process_Value_Option (Argument, Position);
         else
            Process_Flag_Option (Argument);
         end if;
      end Process_Option;

      procedure Process_Token
        (Argument : String;
         Position : in out Positive) is
         Command : Command_Kind;
      begin
         if Argument'Length > 0 and then Argument (Argument'First) = '-' then
            Process_Option (Argument, Position);
         elsif Command_For (Argument, Command) then
            Set_Command (Command);
         else
            Add_Value (Argument);
         end if;
      end Process_Token;

      procedure Validate_Authority_Options is
      begin
         if Item.Command in Authorize_Integration_Command | Authorize_Recovery_Command then
            if Length (Item.Database_Path) = 0 or else Length (Item.Request_Path) = 0 or else Item.Format /= JSON_Output
              or else Item.Config_Explicit or else Length (Item.Project_Selector) > 0
              or else Item.Dry_Run or else Item.Once
            then
               Fail ("authority requires only explicit database, request and JSON format", "qm.cli.authority-options");
               return;
            end if;
         elsif Length (Item.Database_Path) > 0 or else Length (Item.Request_Path) > 0 then
            Fail ("--database and --request require an authority command", "qm.cli.option-scope");
            return;
         end if;
      end Validate_Authority_Options;

      procedure Validate_Planning is
      begin
         if not Item.Config_Explicit or else Length (Item.Deployment_Evidence) = 0
           or else Length (Item.Deployment_Request) = 0 or else Length (Item.Deployment_Policy) = 0
           or else Length (Item.Deployment_Plan) > 0 or else Length (Item.Deployment_Authority) > 0
           or else Item.Format /= JSON_Output or else Element (Item.Config_Path, 1) /= '/'
         then
            Fail ("planning requires explicit configuration, evidence, request, policy and JSON",
                  "qm.cli.deployment-options");
         end if;
      end Validate_Planning;

      procedure Validate_Application is
      begin
         if Length (Item.Deployment_Plan) = 0 or else Length (Item.Deployment_Policy) = 0
           or else Length (Item.Deployment_Authority) = 0 or else Length (Item.Deployment_Request) > 0
           or else Length (Item.Deployment_Evidence) > 0 or else Item.Config_Explicit
           or else Item.Format /= JSON_Output
         then
            Fail ("application requires only exported plan, independent policy, signed authority and JSON",
                  "qm.cli.deployment-options");
         end if;
      end Validate_Application;

      procedure Validate_Deployment_Options is
      begin
         if Length (Item.Supervision) > 0 then
            if Item.Command /= Maintenance_Command or else not Item.Config_Explicit
              or else Length (Item.Deployment_Evidence) = 0 or else Length (Item.Deployment_Policy) = 0
              or else Length (Item.Deployment_Request) + Length (Item.Deployment_Authority)
                + Length (Item.Deployment_Plan) + Length (Item.Project_Selector) > 0
              or else Item.Dry_Run or else Item.Once or else Item.Format /= Terminal_Output
            then
               Fail ("supervised maintenance requires only config, policy and evidence", "qm.cli.supervision");
            end if;
            return;
         end if;
         if Item.Command = Deployment_Plan_Command then Validate_Planning;
         elsif Item.Command = Deployment_Apply_Command then Validate_Application;
         elsif Length (Item.Deployment_Request) > 0 or else Length (Item.Deployment_Policy) > 0
           or else Length (Item.Deployment_Plan) > 0 or else Length (Item.Deployment_Authority) > 0
         then
            Fail ("installation options require deployment-plan or deployment-apply", "qm.cli.option-scope");
         end if;
         if Length (Item.Deployment_Evidence) > 0 and then Item.Command not in Doctor_Command | Deployment_Plan_Command
         then
            Fail ("deployment evidence requires doctor or deployment-plan", "qm.cli.option-scope");
         end if;
      end Validate_Deployment_Options;

      procedure Validate_Options is
         Required : Natural;
      begin
         Validate_Deployment_Options;
         if Result.Kind /= Success then return; end if;
         Validate_Authority_Options;
         if Result.Kind /= Success then return; end if;
         if Item.Once and then Item.Command /= Daemon_Command then
            Fail ("--once is valid only with daemon", "qm.cli.option-scope");
            return;
         elsif Item.Dry_Run and then Item.Command not in
           Maintenance_Command | Daemon_Command | Release_Qualify_Command
         then
            Fail ("--dry-run requires maintenance, daemon, or release-qualify", "qm.cli.option-scope");
            return;
         elsif Length (Item.Project_Selector) > 0
           and then Item.Command not in Maintenance_Command | Daemon_Command
         then
            Fail ("--project requires maintenance or daemon", "qm.cli.option-scope");
            return;
         end if;
         Required :=
           (case Item.Command is
               when Campaign_Create_Command | Campaign_Start_Command | Campaign_Pause_Command
                  | Campaign_Resume_Command | Campaign_Reconcile_Command | Release_Qualify_Command
                  | Approve_Command | Reject_Command => 1,
               when Release_Create_Command | Release_Export_Command | Release_Keygen_Command
                  | Release_Retry_Command
                  | Release_Sign_Command | Release_Verify_Command | Release_SBOM_Command
                  | Reconcile_Assessment_Command => 2,
               when others => 0);
         if Value_Count /= Required then
            Fail
              ("command requires" & Natural'Image (Required) & " operand(s)",
               "qm.cli.operand-count");
         end if;
      end Validate_Options;
   begin
      Item :=
        (Command         => Help_Command,
         Format          => Terminal_Output,
         Config_Path     => To_Unbounded_String (Default_Config),
         Config_Explicit => False,
         Project_Selector => Null_Unbounded_String,
         Primary_Value   => Null_Unbounded_String,
         Secondary_Value => Null_Unbounded_String,
         Database_Path   => Null_Unbounded_String,
         Request_Path    => Null_Unbounded_String,
         Supervision => Null_Unbounded_String,
         Deployment_Evidence => Null_Unbounded_String,
         Deployment_Request => Null_Unbounded_String,
         Deployment_Policy => Null_Unbounded_String,
         Deployment_Plan => Null_Unbounded_String,
         Deployment_Authority => Null_Unbounded_String,
         Dry_Run         => False,
         Once            => False);
      Result := Make_Result (Success);

      if Arguments.Is_Empty then
         return;
      end if;

      while Index <= Arguments.Last_Index loop
         declare
            Argument : constant String := Arguments (Index);
         begin
            Process_Token (Argument, Index);
         end;
         exit when Result.Kind /= Success;
         Index := Index + 1;
      end loop;
      if Result.Kind = Success then
         Validate_Options;
      end if;
   exception
      when others =>  --  AQ: audited exception boundary
         Result := Make_Result
           (Invalid_Request, "invalid command line", "qm.cli.invalid");
   end Parse;
end Quality_Manager.CLI;
