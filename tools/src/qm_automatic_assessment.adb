with Ada.Calendar.Conversions;
with Ada.Characters.Handling;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada_Quality.Checks;
with Ada_Quality.Operation_Inputs;
with Ada_Quality.Storage.Operations;
with GNAT.OS_Lib;
with GNAT.SHA256;
with Hostkit.FS;
with Interfaces;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Quality_Manager.Backlog;
with Quality_Manager.Config;
with Quality_Manager.Frames;
with Quality_Manager.Identities;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Integrations.Observations;
with Quality_Manager.Incidents.Journal;
with Quality_Manager.Integrations.Quality.Operations;
with Quality_Manager.Maintenance.Supervised;
with Quality_Manager.Production;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Release_Policy;
with Quality_Manager.Results;
with Quality_Manager.Model;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;

--  User timer. Never publishes a remediation, approves a plan or integrates.
procedure QM_Automatic_Assessment is
   package C renames Ada.Command_Line;
   package F renames Ada.Directories;
   package D renames Jsonlib.Documents;
   package P renames Quality_Manager.Integrations.Processes;
   package Q renames Quality_Manager.Integrations.Quality;
   package O renames Q.Operations;
   package M renames Quality_Manager.Maintenance.Supervised;
   package I renames Quality_Manager.Identities;
   package R renames Quality_Manager.Results;
   package S renames Quality_Manager.Storage;
   package A renames Quality_Manager.Release_Artifacts;
   package Frames renames Quality_Manager.Frames;
   package OS renames GNAT.OS_Lib;
   subtype U is Unbounded_String;
   subtype Seconds is Interfaces.Unsigned_64;
   use type D.Value_Kind;
   use type Seconds, R.Result_Kind, OS.File_Descriptor, S.Record_Kind, O.Operation_State;
   function T (V : U) return String renames To_String;
   function B (V : String) return U renames To_Unbounded_String;
   function Read (Path : String) return String renames Quality_Manager.Release_Policy.Read_Regular_File;
   function Hash (Value : String) return String is (GNAT.SHA256.Digest (Value));
   function Hex (Value : String) return Boolean is (Quality_Manager.Production.Hex (Value));
   function Trim (V : String) return String is (Ada.Strings.Fixed.Trim (V, Ada.Strings.Both));
   function Image (V : Seconds) return String is (Trim (V'Image));
   function Clock return Seconds is (Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));
   procedure Log (Msg : String) renames Ada.Text_IO.Put_Line;
   procedure Need (Ok : Boolean; Msg : String) is
   begin
      if not Ok then raise Program_Error with Msg; end if;
   end Need;
   procedure Check (Status : R.Operation_Result) is
   begin
      Need (Status.Kind = R.Success, Status.Kind'Image & " " & R.Message (Status));
   end Check;
   procedure Load (Bytes : String; Doc : out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Bytes, Doc, Error, (Max_Depth => 12, Max_Length => 4_194_304,
                             Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Need (not Jsonlib.Errors.Failed (Error), "invalid JSON");
   end Load;
   function Parse (Bytes : String) return D.Document is
   begin
      return Doc : D.Document do
         Load (Bytes, Doc);
      end return;
   end Parse;
   function Get (Doc : D.Document; Name : String) return String is
     (Doc.As_String (Doc.Member (Doc.Root, Name)));
   function Num (Doc : D.Document; Name : String) return Seconds is
     (Seconds (Doc.As_Integer (Doc.Member (Doc.Root, Name))));
   function Line (Data : String) return String is
     (if Data'Length > 0 and then Data (Data'Last) = ASCII.LF then Data (Data'First .. Data'Last - 1) else Data);
   Profile : D.Document;
   function Setting (Name : String) return String is (Get (Profile, Name));
   function Approved_Revision (Doc : D.Document; Id : String) return Seconds is
      Name : constant String := "revision" & Id;
   begin
      --  Existing reviewed profiles predate explicit revision pins.
      if not Doc.Has_Member (Doc.Root, Name) then return 2; end if;
      Need (Doc.Kind (Doc.Member (Doc.Root, Name)) = D.Integer_Value
            and then Doc.As_Integer (Doc.Member (Doc.Root, Name)) > 0, "invalid approved project revision");
      return Num (Doc, Name);
   end Approved_Revision;
   function Home return String is (Setting ("home"));
   function State return String is (Home & "/.local/share/quality-manager/state");
   function Queue return String is (State & "/supervision/");
   function Spool return String is (Home & "/.config/quality-manager/automatic/");
   function Config return String is (Setting ("release") & "/config/production.json");
   function Manager return String is (Setting ("release") & "/bin/quality-manager");
   function Tool (Name : String) return String is (Setting ("tools") & "/" & Name);
   function Root (N : Positive) return String is (Setting ("root" & Trim (N'Image)));
   function Launcher return String is (Root (4) & "/tools/phase12/bin/phase12_run");
   function Collector return String is (Root (4) & "/tools/phase12/bin/coverage_refresh");
   --  Versioned deployments use the same protected runner for the
   --  capacity probe as for the supervised worker, even during local builds.
   function Runner return String is
     (if Profile.Has_Member (Profile.Root, "runner") then Setting ("runner")
      else Root (4) & "/bin/model_runner");
   function Key (Suffix : String) return String is (Home & "/.config/quality-manager/install-operator." & Suffix);
   Unit : constant String := "quality-manager-assessment.service";
   --  Admit one serial assessment under the configured CPU ceiling.
   Assessment_CPU_Slots : constant := 1;
   package Inc renames Quality_Manager.Incidents;
   package Obs renames Quality_Manager.Integrations.Observations;
   package Events renames Quality_Manager.Incidents.Journal;
   function Incident_Dir return String is (Spool (1 .. Spool'Last - 1));
   function Parent_Key (N : Positive) return String is
      Data : U;
   begin
      Frames.Put (Data, "coverage-preparation-v1");
      Frames.Put (Data, Setting ("coordinator"));
      Frames.Put (Data, Root (N));
      return Hash (T (Data));
   end Parent_Key;
   function Input_Key (N : Positive; Source : String) return String is
      Data : U;
   begin
      Frames.Put (Data, Parent_Key (N));
      Frames.Put (Data, Source);
      Frames.Put (Data, Setting ("toolchain"));
      Frames.Put (Data, C.Argument (3));
      return Hash (T (Data));
   end Input_Key;

   procedure Investigate (N : Positive; Source : String; Prior : Inc.Incident);
   procedure Try_Investigation (N : Positive; Source : String; Prior : Inc.Incident) is
   begin
      Investigate (N, Source, Prior);
   exception
      when others =>
         --  Keep the incident open and leave other projects eligible.
         Log ("Blocked: investigation failed for project" & N'Image
              & " incident " & Hash (Inc.Encode (Prior)));
   end Try_Investigation;

   --  Only display a recognized diagnostic, never a dump of subprocess output.
   --  Keep the original byte digest for incident matching.
   function Collector_Detail (Data : String) return String is
      function Find (Pattern : String) return Natural is (Ada.Strings.Fixed.Index (Data, Pattern));
      First : Natural := Find ("coverage test failed:");
   begin
      if Data'Length = 0 then return "no stderr received"; end if;
      if First = 0 then First := Find ("FAIL "); end if;
      if First = 0 then First := Find ("ERROR "); end if;
      if First = 0 then First := Find ("raised "); end if;
      if First = 0 then
         First := Find ("error: ");
         while First > Data'First and then Data (First - 1) not in ASCII.LF | ASCII.CR loop
            First := First - 1;
         end loop;
      end if;
      if First = 0 then First := Find ("gprbuild:"); end if;
      if First = 0 then First := Find ("Another Phase 12 run is active"); end if;
      if First = 0 then First := Find ("alr failed"); end if;
      if First = 0 then First := Find ("gprbuild failed"); end if;
      if First = 0 then return "no recognized diagnostic in stderr"; end if;
      declare
         Last : Natural := First;
      begin
         while Last < Data'Last and then Data (Last + 1) not in ASCII.LF | ASCII.CR loop
            Last := Last + 1;
         end loop;
         declare
            Line : constant String := Data (First .. Last);
            Lower : constant String := Ada.Characters.Handling.To_Lower (Line);
            function Has (Pattern : String) return Boolean is (Ada.Strings.Fixed.Index (Lower, Pattern) > 0);
            Shown : String := Line (First .. Natural'Min (First + 479, Last));
         begin
            if Has ("password") or else Has ("secret") or else Has ("token") or else Has ("authorization:")
              or else Has ("private key") or else Has ("api_key") or else Has ("https://") or else Has ("http://")
            then
               return "[sensitive diagnostic withheld]";
            end if;
            for Ch of Shown loop
               if Ch not in ' ' .. '~' then Ch := ' '; end if;
            end loop;
            return Trim (Shown) & (if Last > Shown'Last then " [truncated]" else "");
         end;
      end;
   end Collector_Detail;

   procedure Capture (N : Positive; Source : String; Output : P.Execution_Result; Sample : Obs.Observation) is
      Parent : constant String := Parent_Key (N);
      Previous : constant Inc.Incident := Events.Load (Incident_Dir, Parent);
      Data : U;
   begin
      Log ("Coverage failure project=" & Root (N) & " source=" & Source
           & " collector=coverage_refresh " & Obs.Diagnostic (Output, Sample)
           & " detail=" & Collector_Detail (T (Output.Error_Output)));
      Frames.Put (Data, Obs.Diagnostic (Output, Sample));
      Frames.Put (Data, Hash (T (Output.Standard_Output)));
      declare
         Event : constant Inc.Incident := Inc.Observe
           (Previous, Parent, Input_Key (N, Source), Hash (T (Data)), Inc.Preparation,
            Inc.Classify (Output, Sample.Kind), Clock);
      begin
         Events.Append (Incident_Dir, Event);
         Log ("incident " & Hash (Inc.Encode (Event)) & " project" & N'Image & " source " & Source
              & " " & Event.Reason'Image & " occurrences" & Event.Occurrences'Image
              & " next=" & Inc.Next_Action (Event)'Image & " check=" & Image (Event.Next_Check));
         Try_Investigation (N, Source, Event);
      end;
   end Capture;
   function Lock_Busy (Output : P.Execution_Result) return Boolean is
     (Output.Started and then not Output.Timed_Out and then not Output.Cancelled
      and then not Output.Output_Exceeded and then Output.Exit_Status = 1 and then Length (Output.Standard_Output) = 0
      and then Output.Error_Output = "Another Phase 12 run is active" & ASCII.LF);
   type Args is array (Positive range <>) of U;
   function Run
     (Exe : String; Params : Args; Timeout : Positive := 60;
      Preparation : Natural := 0; Source : String := "") return String is
      Input : P.Request;
      Output : P.Execution_Result;
   begin
      Input.Executable := B (Exe);
      Input.Working_Directory := B (Root (4));
      Input.Timeout_Seconds := Timeout;
      Input.Environment.Append (B ("HOME=" & Home));
      Input.Environment.Append (B ("PATH=" & Setting ("path")));
      Input.Environment.Append (B ("LANG=C.UTF-8"));
      if Exe = Tool ("monitor") or else (Exe = "/usr/bin/systemctl" and then Params (Params'First) = "--user") then
         Input.Environment.Append (B ("XDG_RUNTIME_DIR=" & Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR")));
      end if;
      for Param of Params loop Input.Arguments.Append (Param); end loop;
      for Attempt in 1 .. 9 loop
         P.Execute (Input, Output);
         --  The launcher refuses the lock before starting any model. Never
         --  replay a started model, an ambiguous error or a timed-out probe.
         exit when Exe /= Launcher or else Attempt = 9 or else not Lock_Busy (Output);
         delay 5.0;
      end loop;
      declare
         use type Obs.Outcome;
         Sample : constant Obs.Observation := Obs.Inspect (Output, False);
      begin
         if Sample.Kind /= Obs.Completed then
            if Preparation > 0 then
               Capture (Preparation, Source, Output, Sample);
               raise Program_Error with "collector " & Obs.Diagnostic (Output, Sample);
            end if;
            raise Program_Error with "command failed " & Exe & " "
              & Slice (Output.Error_Output, 1, Natural'Min (Length (Output.Error_Output), 180));
         end if;
      end;
      return T (Output.Standard_Output);
   end Run;
   function Workspace_Busy return Boolean is
      Shared : constant String := Root (4) & "/tools/phase12-run";
      Lock_Path : constant String := (if F.Exists (Shared) then Shared else Launcher);
      Input : P.Request;
      Output : P.Execution_Result;
   begin
      --  Probe the launcher's own inode without holding it across a child
      --  invocation. The launcher remains authoritative if another job races us.
      Input.Executable := B ("/usr/bin/flock");
      Input.Working_Directory := B (Root (4));
      Input.Timeout_Seconds := 10;
      for Arg of Args'[B ("-n"), B ("-E"), B ("75"), B (Lock_Path), B ("/usr/bin/true")] loop
         Input.Arguments.Append (Arg);
      end loop;
      P.Execute (Input, Output);
      Need (Output.Started and then not Output.Timed_Out and then not Output.Cancelled
            and then not Output.Output_Exceeded and then Output.Exit_Status in 0 | 75, "workspace check failed");
      return Output.Exit_Status = 75;
   end Workspace_Busy;

   function Show (Field : String) return String is
     (Line (Run ("/usr/bin/systemctl", [B ("show"), B (Unit), B ("-p"), B (Field), B ("--value")])));
   function Idle return Boolean is (Show ("ActiveState") in "inactive" | "failed" and then Show ("MainPID") = "0");
   function Repair_Pending (Runtime, Project : String) return Boolean is
     (F.Exists (Runtime & "/quality-manager-low-risk-" & Project & "/repair.json.sig"));

   function Signed_Repair_Pending return Boolean is
      Runtime : constant String := Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR");
   begin
      Need (Runtime /= "" and then Runtime (Runtime'First) = '/', "missing user runtime directory");
      return (for some N in 1 .. 5 => Repair_Pending (Runtime, F.Simple_Name (Root (N))));
   end Signed_Repair_Pending;

   --  Path activation can start a second queue check as soon as the first worker
   --  exits. A PID change alone does not mean the shared stores are available.
   procedure Await_Quiet_Worker is
      Stable : Natural := 0;
   begin
      while Stable < 2 loop
         if Idle then
            Stable := Stable + 1;
         else
            if Stable > 0 then Log ("waiting for follow-up assessment queue check"); end if;
            Stable := 0;
         end if;
         if Stable < 2 then delay 2.0; end if;
      end loop;
   end Await_Quiet_Worker;

   procedure Pin (Path, Expected : String) is
      Digest : constant String := Run ("/usr/bin/sha256sum", [B ("--"), B (Path)]);
   begin
      Need (Hex (Expected) and then Digest'Length >= 64 and then Digest (1 .. 64) = Expected,
            "changed deployment file " & Path);
   end Pin;
   procedure Save (Path, Bytes : String) is
      Tmp : constant String := Path & ".new";
      File : OS.File_Descriptor;
      Ok : Boolean;
   begin
      if F.Exists (Tmp) then F.Delete_File (Tmp); end if;
      File := OS.Create_New_File (Tmp, OS.Binary);
      Need (File /= OS.Invalid_FD, "cannot create " & Tmp);
      Ok := OS.Write (File, Bytes'Address, Bytes'Length) = Bytes'Length;
      OS.Close (File);
      Need (Ok, "short write");
      OS.Rename_File (Tmp, Path, Ok);
      Need (Ok, "cannot publish " & Path);
   end Save;
   procedure Sign (Path, Data : String) is
      Status : R.Operation_Result;
   begin
      A.Write_Signed (Path, Key ("key"), Setting ("operator"), Data, Status);
      Check (Status);
      A.Verify_Exact (Path, Key ("pub"), Setting ("operator"), Hash (Data), Status);
      Check (Status);
   end Sign;
   function Current_Report (Data, Source, Toolchain : String) return Boolean is
      function Field (Name : String) return String is
         Prefix : constant String := ASCII.LF & Name & "=";
         Lines : constant String := ASCII.LF & Data & ASCII.LF;
         First : constant Natural := Ada.Strings.Fixed.Index (Lines, Prefix);
         Start : constant Positive := First + Prefix'Length;
      begin
         if First = 0 or else Ada.Strings.Fixed.Index (Lines, Prefix, Start) /= 0 then return ""; end if;
         return Lines (Start .. Ada.Strings.Fixed.Index (Lines, "" & ASCII.LF, Start) - 1);
      end Field;
   begin
      return Field ("complete") = "true" and then Field ("inventory") = "gcov-production-lines-v3"
        and then Field ("source_fingerprint") = Source and then Field ("toolchain_fingerprint") = Toolchain
        and then Natural'Value (Field ("covered")) <= Positive'Value (Field ("total"));
   exception
      when Constraint_Error => return False;
   end Current_Report;

   function Managed (N : Positive; Pins : D.Document) return Boolean is
     (N in 1 .. 5 and then Pins.Has_Member (Pins.Root, "coverage_refresh_sha"));

   function Managed (N : Positive) return Boolean is (Managed (N, Profile));

   procedure Check_Collector is
      Dir : constant String := Root (4) & "/tools/";
   begin
      Pin (Collector, Setting ("coverage_refresh_sha"));
      Pin (Dir & "automatic_integration/coverage_report.gpr", Setting ("coverage_project_sha"));
      Pin (Dir & "automatic_integration/qm_coverage_report.adb", Setting ("coverage_report_sha"));
   end Check_Collector;

   function Report_Hash (Path : String) return String is
     (Hash (if F.Exists (Path) then Read (Path) else "absent"));

   function Needs_Refresh (N : Positive; Path, Source : String) return Boolean is
      Stability : constant String := Root (N) & "/coverage/gcov-stability.txt";
   begin
      return not F.Exists (Path) or else not Current_Report (Read (Path), Source, Setting ("toolchain"))
        or else (N = 1 and then (not F.Exists (Stability) or else Report_Hash (Stability) /= Report_Hash (Path)));
   end Needs_Refresh;

   function Independent (Target : Positive; Active : Seconds) return Boolean is
     (Target <= 5 and then Active in 1 .. 5 and then Seconds (Target) /= Active);

   function Preparing_Allowed (N : Positive) return Boolean is
      Runtime : constant String := Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR");
   begin
      if Runtime = "" or else Runtime (Runtime'First) /= '/'
        or else Repair_Pending (Runtime, F.Simple_Name (Root (N)))
      then return False; end if;
      if Idle then return not F.Exists (Queue & "grant"); end if;
      --  Only a fully handed-off request identifies an unrelated active worker.
      --  Never read or open a coordinator store from the coverage process.
      if not F.Exists (Queue & "request.json") then return False; end if;
      declare
         Request : constant D.Document := Parse (Read (Queue & "request.json"));
         Active : constant Seconds := Num (Request, "project");
      begin
         return Independent (N, Active) and then Get (Request, "kind") = "supervised-request"
           and then Num (Request, "schema_version") = 1 and then Get (Request, "database") = Setting ("quality_id")
           and then Get (Request, "coordinator") = Setting ("coordinator")
           and then Get (Request, "path") = Root (Positive (Active));
      end;
   end Preparing_Allowed;

   procedure Refresh (N : Positive; Source, Path, Prior : String) is
      Id : constant String := Trim (N'Image);
      Dir : constant String := Root (N) & "/coverage";
      Enabled : constant String := Spool & "coverage-enabled";
      Stability : constant String := Dir & "/gcov-stability.txt";
      Inherited : Boolean := False;
      function Collect return String is
      begin
         if Quality_Manager.Backlog.Enabled and then F.Exists (Path)
           and then (N /= 1 or else Report_Hash (Stability) = Prior)
         then
            declare
               Proof : constant Quality_Manager.Backlog.Coverage_Proof :=
                 Quality_Manager.Backlog.Load.Documentation (N);
               Data : constant String := Read (Path);
               Derived : constant String := Quality_Manager.Backlog.Carry_Forward (Proof, Source, Data);
            begin
               if Derived'Length in 1 .. 262_144 and then Proof.Report = Prior
                 and then Current_Report (Data, Proof.Baseline, Setting ("toolchain"))
                 and then Ada.Strings.Fixed.Index (Data, ASCII.LF & "file_") > 0
               then
                  Inherited := True;
                  Log ("Reusing measured coverage for documentation project " & Id & " from " & Proof.Baseline);
                  return Derived;
               end if;
            end;
         end if;
         Check_Collector;
         Log ("refreshing coverage for project " & Id & " " & Source);
         return Run
           (Launcher, [B (Collector),
            B (Id), B (Source), B (Setting ("toolchain")), B (Setting ("quality"))], (if N = 4 then 7_200 else 3_600),
            Preparation => (if C.Argument (1) = "--prepare" then N else 0), Source => Source);
      end Collect;
      function Safe return Boolean is
        (F.Exists (Enabled) and then not Hostkit.FS.Is_Link (Enabled)
         and then not Hostkit.FS.Is_Link (Dir) and then not Hostkit.FS.Is_Link (Path)
         and then not Hostkit.FS.Is_Link (Path & ".new")
         and then (N /= 1 or else (not Hostkit.FS.Is_Link (Stability)
                   and then not Hostkit.FS.Is_Link (Stability & ".new"))));
   begin
      Need (Safe and then (if C.Argument (1) = "--prepare" then Preparing_Allowed (N) else Idle),
            "coverage disabled, unsafe destination or assessment busy");
      declare
         Previous : constant String := (if N = 1 then Report_Hash (Stability) else "");
         Report : constant String := Collect;
      begin
         Need (Report'Length in 1 .. 262_144 and then Current_Report (Report, Source, Setting ("toolchain"))
               and then Ada.Strings.Fixed.Index (Report, ASCII.LF & "file_") > 0, "invalid coverage result");
         Need (Safe, "coverage destination or enrollment changed");
         Need (Report_Hash (Path) = Prior, "coverage summary changed during collection");
         Need ((if C.Argument (1) = "--prepare" then Preparing_Allowed (N) else Idle),
               "coverage publication deferred by active work");
         Need (N /= 1 or else Report_Hash (Stability) = Previous, "coverage stability evidence changed");
         declare
            Current : constant String := Ada_Quality.Checks.Source_Fingerprint (Root (N));
         begin
            Need (Current = Source, "coverage source changed from " & Source & " to " & Current);
         end;
         if not F.Exists (Dir) then F.Create_Directory (Dir); end if;
         --  Publish the summary last. An interruption between the two
         --  renames is detected by Needs_Refresh on the next timer tick.
         if not Inherited and then C.Argument (1) = "--prepare" then
            Events.Stage_Report (Incident_Dir, Parent_Key (N), Input_Key (N, Source), Hash (Report));
         end if;
         if N = 1 then Save (Stability, Report); end if;
         Save (Path, Report);
         if not Inherited and then C.Argument (1) = "--prepare" then
            Events.Record_Report (Incident_Dir, Parent_Key (N), Input_Key (N, Source), Hash (Report));
         end if;
         Log ((if Inherited then "carried forward" else "refreshed") & " coverage for project " & Id
              & " " & Hash (Report));
      end;
   end Refresh;

   procedure Validate is
   begin
      Need (Hash (Hash (Read (Config)) & Hash (Read (Setting ("evidence"))) & Hash (Read (Setting ("policy"))))
            = Setting ("binding"), "deployment binding changed");
      Pin (Manager, Setting ("manager_sha"));
      Pin (Tool ("request"), Setting ("request_sha"));
      Pin (Tool ("capacity"), Setting ("capacity_sha"));
      Pin (Tool ("monitor"), Setting ("monitor_sha"));
      Pin (Setting ("quality"), Setting ("quality_sha"));
      declare
         Doc : constant D.Document := Parse (Read (Config));
      begin
         Need (Runner = Doc.As_String (Doc.Member (Doc.Member (Doc.Root, "runtime"), "model_runner")),
               "runner differs from deployment");
      end;
      Pin (Runner, Setting ("runner_sha"));
      Pin (Launcher, Setting ("launcher_sha"));
      if Managed (3) then Check_Collector; end if;
      Pin (Key ("pub"), Setting ("operator"));
      Need (Show ("User") = Setting ("user") and then Show ("KillMode") = "control-group"
            and then Ada.Strings.Fixed.Index (Show ("ExecStart"), Setting ("binding")) > 0
            and then Ada.Strings.Fixed.Index (Show ("TemporaryFileSystem"), "size=6442450944") > 0,
            "isolated assessment worker differs");
      Need (Line (Run ("/usr/bin/systemctl", [B ("is-active"), B ("quality-manager-assessment.path")])) = "active",
            "watcher inactive");
   end Validate;

   function Export (N : Positive; Work : String; Generation : Seconds; Failed : Natural) return String is
      Base : constant Args := [B (Config), B ("local-observe"), B (Setting ("evidence")),
                               B (Setting ("quality_id")), B (Root (N))];
      Resume : constant Args := Base & [B (Work), B (Image (Generation))];
   begin
      --  Allow the 360-second portfolio check and other probes before the request is issued.
      return Run (Tool ("request"), (if Failed > 0 then Resume & B (Trim (Failed'Image))
                                     elsif Work /= "" then Resume else Base), 450);
   end Export;
   function Valid_Window (Issued, Expires, Now : Seconds; Archived : Boolean) return Boolean is
     (Issued > 0 and then Issued <= Now and then Expires > Issued
      and then (Expires - Issued = M.Assessment_Grant_Seconds
                or else (Archived and then Expires - Issued = 300))
      and then (if Archived then Expires <= Now else Expires > Now and then Expires - Now > 115));

   procedure Verify_Request
     (N : Positive; Data, Grant, Source, Work : String; Generation : Seconds; Failed : Natural;
      Archived : Boolean := False) is
      Doc : constant D.Document := Parse (Data);
      Job : M.Request;
      Id : constant String := Trim (N'Image);
   begin
      Job.Operation := (if Failed > 0 then M.Reconcile_Failure
                        elsif Work /= "" then M.Resume_Planning else M.Assess_And_Plan);
      Job.Failed_Run := Failed;
      Job.Work_Id := B (Work);
      Job.Work_Generation := Generation;
      Job.Project := (B (Setting ("quality_id")), N, B (Root (N)));
      Job.Coordinator := B (Setting ("coordinator"));
      Job.Deployment_Id := B ("local-observe");
      --  An expired original assessment identifies a historical observation.
      --  Its operator signature covers the old config digest. Never execute
      --  that config or use it for new work or a failure reconciliation.
      if Archived and then Work = "" and then Failed = 0 and then Generation = 0 then
         Need (Get (Doc, "action") = "assess-and-plan" and then Hex (Get (Doc, "config_sha256")),
               "invalid historical assessment");
         Job.Config_SHA256 := B (Get (Doc, "config_sha256"));
      else
         Job.Config_SHA256 := B (Hash (Read (Config)));
      end if;
      Job.Inspection := B (Get (Doc, "inspection"));
      Job.Policy_SHA256 := B (Setting ("policy" & Id));
      Job.Native_Id := B (Setting ("native" & Id));
      Job.Source := B (Source);
      Job.Policy := B (Setting ("quality_policy"));
      Job.Toolchain := B (Setting ("toolchain"));
      Job.Revision := Approved_Revision (Profile, Id);
      Job.Issued := Num (Doc, "issued");
      Job.Expires := Num (Doc, "expires");
      Need (Grant /= "" and then Grant = M.Document (Job)
            and then Valid_Window (Job.Issued, Job.Expires, Clock, Archived),
            "export differs from approved scope or expired");
   end Verify_Request;

   function Recent (Stamp, Now : Seconds) return Boolean is
     (Stamp > 0 and then Stamp <= Now and then Now - Stamp <= 5);

   function Fresh_For_Handoff (Oldest, Now : Seconds) return Boolean is
     (Oldest > 0 and then Oldest <= Now and then Now - Oldest < 8);

   function Observe
     (N : Positive; Job, Folder : String; Capacity_Sample : not null access function return U) return String is
      Doc : D.Document;
      procedure Text (Name, Value : String) is
      begin
         Doc.Set_Member (Doc.Root, Name, Doc.New_String (Value));
      end Text;
      procedure Number (Name : String; Value : Seconds) is
      begin
         Doc.Set_Member (Doc.Root, Name, Doc.New_Integer (Long_Long_Integer (Value)));
      end Number;
      procedure Record_Check (Name, Data : String; Digest : String := "") is
      begin
         Save (Folder & "/" & Name, Data);
         Text (Name, (if Digest = "" then Hash (Data) else Digest));
         Text (Name & "_state", "available");
      end Record_Check;
      function Inbox (Name : String) return String is
         Data : constant String := Run
           (Manager, [B ("notifications"), B ("list"), B ("--database"), B (State & "/" & Name & ".db")]);
         Reply : constant D.Document := Parse (Data);
      begin
         Need (Reply.Length (Reply.Member (Reply.Root, "notifications")) = 0, "pending notifications");
         return Data;
      end Inbox;
      function Model_Start_Offset return Duration is
         Settings : Quality_Manager.Config.Settings;
         Status : R.Operation_Result;
      begin
         Quality_Manager.Config.Load_Production (Config, "local-observe", Settings, Status);
         Check (Status);
         return Duration'Min (5.0, Duration (Settings.Production.Resource_Sampling_Seconds) / 2);
      end Model_Start_Offset;
      Offset : constant Duration := Model_Start_Offset;
      Sample, Model, Report, Inboxes, Cap : U;
      Oldest : Seconds := 0;
      Backup : constant String := Setting ("backup");
      Digest : constant String := Setting ("manifest");
   begin
      Doc.Set_Root (Doc.New_Object);
      Text ("kind", "supervised-observations");
      Number ("schema_version", 1);
      Text ("root", Root (N));
      Text ("job", Job);
      begin
         --  A warm model can finish in one second. Start it midway through
         --  capacity sampling so it stays fresh until the sample is available.
         delay Offset;
         Model := B (Run (Launcher,
                         [B (Runner), B ("run"), B (Setting ("model")),
                          B ("--backend"), B ("cpu"), B ("--threads"), B ("6"), B ("--raw"),
                          B ("--prompt"), B ("1 + 1 ="), B ("--temperature"), B ("0"),
                          B ("--max-tokens"), B ("2")], 45));
         Oldest := Clock;
         Need (Trim (Line (T (Model))) = "2", "model probe failed");
         Sample := Capacity_Sample.all;
         Need (Length (Sample) > 0, "capacity probe deferred, no sample available");
         Cap := B (Run (Setting ("quality"), [B ("assessment-operation"), B ("capabilities")]));
         declare
            Reply : constant D.Document := Parse (T (Cap));
         begin
            Need (Reply.As_Boolean (Reply.Member (Reply.Root, "registered_source")), "assessment unavailable");
         end;
         Need (Hash (Read (Backup & "/manifest.v1")) = Digest
               and then Ada.Strings.Fixed.Index
                 (Read (State & "/backup-schedule.v1"), "COMMITTED11: " & Setting ("backup_id") & "64:" & Digest) > 0,
               "backup evidence differs");
         Report := B (Run (Manager, [B ("--config"), B (Config), B ("status"), B ("--format"), B ("json")]));
         Need (Get (Parse (T (Report)), "database_identity") = Setting ("coordinator"), "wrong coordinator");
         Inboxes := B (Inbox ("coordinator") & " " & Inbox ("supervisor"));
      end;
      declare
         Capacity : constant D.Document := Parse (T (Sample));
         Monitor : constant String := Line (Run (Tool ("monitor"),
           [B (Config), B ("local-observe"), B (Setting ("coordinator")), B (Setting ("binding")),
            B (Hash (Read (Config)))]));
         Blank : constant Natural := Ada.Strings.Fixed.Index (Monitor, " ", Ada.Strings.Backward);
         Stamp : constant Seconds := Seconds'Value (Monitor (12 .. Blank - 1));
         Identity : constant String := Monitor (Blank + 1 .. Monitor'Last);
         procedure Copy (Name : String) is
         begin
            Number (Name, Num (Capacity, Name));
         end Copy;
      begin
         Need (Monitor (1 .. 11) = "RESPONSIVE " and then Hex (Identity) and then Stamp <= Clock,
               "heartbeat unverified");
         Need (Get (Capacity, "result") = "SUCCESS" and then Get (Capacity, "config_sha256") = Hash (Read (Config))
               and then Num (Capacity, "workers") = Assessment_CPU_Slots
               and then Num (Capacity, "observed") <= Clock, "invalid capacity measurement");
         Oldest := Seconds'Min (Oldest, Seconds'Min (Stamp, Num (Capacity, "observed")));
         Copy ("workers"); Copy ("scratch"); Copy ("memory"); Copy ("disk"); Copy ("processors"); Copy ("cpu");
         Number ("observed", Oldest);
         Record_Check ("COORDINATOR", Monitor, Identity);
         Record_Check ("CAPACITY", T (Sample));
      end;
      Record_Check ("BACKUP", Backup & " " & Digest, Digest);
      Record_Check ("LOCAL_INBOX", T (Inboxes));
      Record_Check ("MODEL", T (Model));
      Record_Check ("STATE_INTEGRITY", T (Report));
      Record_Check ("ASSESSMENT", T (Cap));
      --  All components share one signed timestamp. Recollect the entire set
      --  rather than substituting a later timestamp for an earlier reading.
      if not Fresh_For_Handoff (Oldest, Clock) then return ""; end if;
      return Jsonlib.Serializers.To_String (Doc) & ASCII.LF;
   end Observe;

   type Progress is record
      Source, Original, Latest, Coverage, Refresh_Event : U;
      Attempts, Resumptions : Natural := 0;
      Backoff : Natural range 0 .. 5 := 0;
      Retry_At : Seconds := 0;
   end record;
   function Encode (Item : Progress) return String is
      Data : U;
   begin
      Frames.Put (Data, T (Item.Source));
      Frames.Put (Data, T (Item.Coverage));
      Frames.Put (Data, T (Item.Original));
      Frames.Put (Data, T (Item.Latest));
      Frames.Put (Data, Item.Attempts'Image);
      Frames.Put (Data, Item.Resumptions'Image);
      if Item.Refresh_Event /= "" then
         Frames.Put (Data, "model-enrolled-v1");
         Frames.Put (Data, T (Item.Refresh_Event));
      end if;
      if Item.Backoff > 0 then
         Frames.Put (Data, Item.Backoff'Image);
         Frames.Put (Data, Image (Item.Retry_At));
      end if;
      return T (Data);
   end Encode;
   function Decode (Data : String) return Progress is
      Item : Progress;
      Pos : Positive := 1;
   begin
      Item.Source := B (Frames.Take (Data, Pos));
      Item.Coverage := B (Frames.Take (Data, Pos));
      Item.Original := B (Frames.Take (Data, Pos));
      Item.Latest := B (Frames.Take (Data, Pos));
      declare
         Tries : constant String := Frames.Take (Data, Pos);
         Resumes : constant String := Frames.Take (Data, Pos);
      begin
         Item.Attempts := Natural'Value (Tries);
         Item.Resumptions := Natural'Value (Resumes);
      end;
      if Pos <= Data'Last then
         declare
            Start : constant Positive := Pos;
         begin
            if Frames.Take (Data, Pos) = "model-enrolled-v1" then
               Item.Refresh_Event := B (Frames.Take (Data, Pos));
               Need (Hex (T (Item.Refresh_Event)), "invalid model enrollment event");
            else
               Pos := Start;
            end if;
         end;
      end if;
      if Pos <= Data'Last then
         Need (Data (Pos) in '0' .. '9', "invalid progress extension");
         declare
            Level : constant String := Frames.Take (Data, Pos);
            Retry : constant String := Frames.Take (Data, Pos);
         begin
            Item.Backoff := Natural'Value (Level);
            Item.Retry_At := Seconds'Value (Retry);
         end;
         Need (Item.Backoff > 0 and then Item.Retry_At > 0, "invalid retry delay");
      end if;
      Need (Encode (Item) = Data and then Quality_Manager.Production.Hex (T (Item.Source), 16)
            and then Hex (T (Item.Coverage))
            and then ((Item.Original = "" and then Item.Latest = "" and then Item.Resumptions = 0)
                      or else (Hex (T (Item.Original)) and then Hex (T (Item.Latest)) and then Item.Attempts > 0
                               and then (Item.Resumptions = 0) = (Item.Original = Item.Latest))),
            "invalid scheduler state");
      return Item;
   end Decode;
   --  Counts describe history, never eligibility. Saturation prevents an
   --  arithmetic overflow from disabling a long-lived installation.
   function Increment (Count : Natural) return Natural is
     (if Count = Natural'Last then Count else Count + 1);

   procedure Schedule_Retry (Item : in out Progress; Now : Seconds) is
   begin
      Item.Backoff := Natural'Min (5, Item.Backoff + 1);
      Item.Retry_At := Now + Seconds'Min (3_600, 300 * 2 ** (Item.Backoff - 1));
   end Schedule_Retry;

   --  A signed dispatch is provisional until the coordinator admits work.
   procedure Defer_Admission (Item : in out Progress; Now : Seconds) is
   begin
      Need (Item.Attempts > 0 and then Item.Resumptions = 0, "invalid admission state");
      Item.Attempts := Item.Attempts - 1;
      Schedule_Retry (Item, Now);
   end Defer_Admission;

   function Work_Id (Job : String) return String is
     (I.Canonical_Digest ([I.Text_Value ("maintenance-assessment"), I.Text_Value (Job)]));
   type Cleanup_Mode is (Completed, Detach_Intent, Finish_Withdrawal);
   procedure Clean (Folder : String; Mode : Cleanup_Mode := Completed) is
      procedure Remove (Name, Target : String; Validate_Only : Boolean) is
      begin
         Need (not Hostkit.FS.Is_Link (Queue & Name), "linked queue entry");
         if F.Exists (Queue & Name) then
            Need (not Hostkit.FS.Is_Link (Queue & Name) and then not Hostkit.FS.Is_Link (Folder & "/" & Target)
                  and then Run ("/usr/bin/test", [B (Queue & Name), B ("-ef"), B (Folder & "/" & Target)]) = "",
                  "foreign queue entry");
            if not Validate_Only and then (Mode /= Detach_Intent or else Name = "intent.json") then
               F.Delete_File (Queue & Name);
            end if;
         end if;
      end Remove;
   begin
      --  Verify the entire set before removing any link. Recheck each inode
      --  at removal and leave the grant in place until the other links are gone.
      for Validate_Only in reverse Boolean loop
         if Mode = Completed then
            Remove ("request.json", "request.json", Validate_Only);
         else
            Need (not F.Exists (Queue & "request.json") and then not Hostkit.FS.Is_Link (Queue & "request.json"),
                  "final request during withdrawal");
            if Mode = Finish_Withdrawal then
               Need (not F.Exists (Queue & "intent.json"), "intent republished during withdrawal");
            end if;
         end if;
         Remove ("intent.json", "request.json", Validate_Only);
         Remove ("observations.json.sig", "observations.json.sig", Validate_Only);
         Remove ("observations.json", "observations.json", Validate_Only);
         Remove ("grant.sig", "grant.sig", Validate_Only);
         Remove ("grant", "grant", Validate_Only);
      end loop;
   end Clean;

   function Unsubmitted (Latest, Owner : String; Final_Present : Boolean) return Boolean is
     (not Final_Present and then Hex (Latest) and then Latest = Owner);

   Worker_Draining : exception;

   --  A live intent keeps the worker eligible for timer activation. Detach
   --  it under the publisher lock before testing for a quiet interval.
   --  The grant fences subsequent stages across restarts until both checks pass.
   procedure Drain_Intent
     (Detach : not null access procedure;
      Quiet : not null access function return Boolean;
      Finish : not null access procedure) is
   begin
      Detach.all;
      if not Quiet.all then raise Worker_Draining; end if;
      Finish.all;
   end Drain_Intent;

   --  The coordinator lock excludes another publisher. An intent alone
   --  permits inspection only. Never withdraw a submitted request here.
   procedure Withdraw (N : Positive; Job : String) is
      Folder : constant String := Spool & Job;
      Status : R.Operation_Result;
      procedure Check_Owner is
         Current : constant Progress := Decode (Read (Spool & "state-" & Trim (N'Image)));
      begin
         Need (Unsubmitted (T (Current.Latest), Job,
                            F.Exists (Queue & "request.json") or else Hostkit.FS.Is_Link (Queue & "request.json"))
               and then Hash (Read (Queue & "grant")) = Job, "assessment publication changed");
         A.Verify_Exact (Folder & "/grant", Key ("pub"), Setting ("operator"), Job, Status);
         Check (Status);
      end Check_Owner;
      procedure Detach is
      begin
         Check_Owner;
         Clean (Folder, Detach_Intent);
         Log ("unsubmitted intent detached for project" & N'Image & " job=" & Job);
      end Detach;
      function Quiet return Boolean is
      begin
         if not Idle then return False; end if;
         delay 2.0;
         return Idle;
      end Quiet;
      procedure Finish is
      begin
         Check_Owner;
         if not Idle then raise Worker_Draining; end if;
         Clean (Folder, Finish_Withdrawal);
         Log ("withdrew unsubmitted project" & N'Image & " job=" & Job);
      end Finish;
   begin
      Drain_Intent (Detach'Access, Quiet'Access, Finish'Access);
   end Withdraw;
   function Grant_Line (Data : String) return String is
      --  Text_IO.Put of an LF-terminated document can append a final empty line.
      --  Retain exactly one LF. Verify_Request compares the entire canonical grant.
     (if Data'Length >= 2 and then Data (Data'Last - 1 .. Data'Last) = ASCII.LF & ASCII.LF
      then Data (Data'First .. Data'Last - 1) else Data);

   function Can_Await_Start (Started, Now, Expires : Seconds) return Boolean is
     (Now >= Started and then Now < Expires and then Expires - Now > 30);

   --  Progress callbacks also publish during inspection. These pulses
   --  demonstrate liveness but cannot establish readiness for observations.
   function Sample_Delay (Started, Pulse, Expires : Seconds) return Seconds is
   begin
      if Pulse < Started or else Pulse >= Expires or else Expires - Pulse <= 30 then return 0; end if;
      return Seconds'Min (Seconds'Max (10, Pulse - Started), Expires - Pulse - 30);
   end Sample_Delay;

   function Inspection_Wait (Now, Listen_At : Seconds) return Seconds is
     (if Now >= Listen_At then 0 else Seconds'Min (5, Listen_At - Now));

   function Handoff return String is
     (Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR") & "/quality-manager-handoff/");

   function Can_Yield (Capacity, Execution, Integration, Global : S.Stored_Entity; Now : Seconds) return Boolean is
      Pos : Positive := 1;
      Owner : constant String := Frames.Take (T (Capacity.Payload), Pos);
      Raw : constant String := Frames.Take (T (Capacity.Payload), Pos);
   begin
      return Hex (Owner) and then Execution.State = Owner and then Integration.State = Owner
        and then Global.State = Owner and then Seconds'Value (T (Global.Payload)) = 0
        and then Seconds'Value (Raw) > Now and then Seconds'Value (T (Execution.Payload)) > Now
        and then Seconds'Value (T (Integration.Payload)) > Now;
   end Can_Yield;

   function Reserved (N : Positive; Job : String) return Boolean is
      DB : S.Store;
      Status : R.Operation_Result;
      Capacity, Execution, Integration, Global : S.Stored_Entity;
      Subject : constant String := S.Project_Record_Key ((B (Setting ("quality_id")), N, B (Root (N))));
      Digest : constant String := Subject (Subject'Last - 63 .. Subject'Last);
      function Load_Row (Key : String; Row : out S.Stored_Entity) return Boolean is
      begin
         S.Read (DB, Key, Row, Status);
         return Status.Kind = R.Success and then Row.Kind = S.Lease_Record and then not Row.Terminal;
      end Load_Row;
   begin
      S.Open (DB, State & "/coordinator.db", False, Status, Require_Existing => True);
      if Status.Kind /= R.Success then return False; end if;
      if S.Identity (DB) /= Setting ("coordinator")
        or else not Load_Row ("capacity:" & Job, Capacity)
        or else not Load_Row ("lease:project-execution:" & Digest, Execution)
        or else not Load_Row ("lease:project-integration:" & Digest, Integration)
        or else not Load_Row ("lease:active-coordinator", Global)
      then return False; end if;
      return Can_Yield (Capacity, Execution, Integration, Global, Clock);
   exception
      when Constraint_Error | Frames.Invalid => return False;
   end Reserved;

   --  The first systemd command runs under flock. Only a committed reservation
   --  lets the second command supervise the same worker without that lock.
   procedure Drain is
      Marker : constant String := Handoff & "worker";
   begin
      if not F.Exists (Marker) then return; end if;
      declare
         PID : constant String := Read (Marker);
         Job : constant String := Hash (Read (Queue & "grant"));
         N : constant Positive := Positive (Num (Parse (Read (Queue & "request.json")), "project"));
         Current : constant Progress := Decode (Read (Spool & "state-" & Trim (N'Image)));
      begin
         Need (N <= 5 and then Current.Latest = Job and then PID /= "0", "handoff identity differs");
         if Show ("MainPID") = PID then
            for Other in 1 .. 5 loop
               if Independent (Other, Seconds (N)) then
                  declare
                     Name : constant String := F.Simple_Name (Root (Other));
                  begin
                     if F.Exists (Spool & "low-risk-" & Name & ".enabled") then
                        declare
                           Output : constant String := Run
                             ("/usr/bin/systemctl", [B ("--user"), B ("--no-block"), B ("start"),
                              B ("quality-manager-low-risk-" & Name & ".service")]);
                        begin
                           if Output /= "" then Log (Output); end if;
                        end;
                     end if;
                  exception
                     when E : others => Log ("repair handoff deferred " & Ada.Exceptions.Exception_Message (E));
                  end;
               end if;
            end loop;
         end if;
         while Show ("MainPID") = PID loop delay 5.0; end loop;
         Clean (Spool & Job);
         Await_Quiet_Worker;
      end;
   end Drain;

   --  Let an assessment that lost a workspace race have the next free
   --  slot. RuntimeDirectory removes the export marker even on process death.
   function Turn_Path return String is (Spool & "assessment-waiting");
   function Recent_Turn (Since, Now : Seconds) return Boolean is
     (Since <= Now and then Now - Since < 600);
   function Repair_Probe_Waiting return Boolean is
      Runtime : constant String := Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR");
   begin
      return (for some N in 1 .. 5 =>
                F.Exists (Runtime & "/quality-manager-low-risk-" & F.Simple_Name (Root (N)) & "/awaiting-probe"));
   end Repair_Probe_Waiting;

   function Assessment_Turn return Boolean is
     (F.Exists (Handoff & "exporting") or else
        (F.Exists (Turn_Path) and then Recent_Turn (Seconds'Value (Read (Turn_Path)), Clock)));

   procedure Wait_For_Workspace is
   begin
      if C.Argument (1) = "--parallel" then
         Save (Turn_Path, Image (Clock));
         Log ("workspace busy, requesting the next assessment slot");
      else
         Log ("workspace busy, Phase 12 lock held, " & C.Argument (1) & " deferred until the next cycle");
      end if;
   end Wait_For_Workspace;

   package Queue_Policy renames Quality_Manager.Backlog;
   use type Queue_Policy.Evidence_Need;

   procedure Submit
     (N : Positive; Path : String; Item : in out Progress; Generation : Seconds; Failed : Natural;
      Source_Only : Boolean := False) is
      Work : constant String := (if Generation = 0 then "" else Work_Id (T (Item.Original)));
      Reply : constant String := Export (N, Work, Generation, Failed);
      Split : constant Natural := Ada.Strings.Fixed.Index (Reply, "" & ASCII.LF);
      Data : constant String := Reply (1 .. Split);
      Grant : constant String := Grant_Line (Reply (Split + 1 .. Reply'Last));
      Job : constant String := Hash (Grant);
      Folder : constant String := Spool & Job;
      Before, PID, Invocation : U;
      Published_Grant : Boolean := False;
      Expires : constant Seconds := Num (Parse (Data), "expires");
      function Same_Worker return Boolean is
        (Clock < Expires and then Show ("MainPID") = T (PID)
         and then Show ("InvocationID") = T (Invocation));
      Started : Seconds;
      procedure Publish (Name : String; Target : String := "") is
      begin
         Need (Hostkit.FS.Create_Hard_Link (Folder & "/" & Name, Queue & (if Target = "" then Name else Target)),
               "cannot publish " & Name);
      end Publish;
   begin
      Verify_Request (N, Data, Grant, T (Item.Source), Work, Generation, Failed);
      Need (Idle and then not F.Exists (Queue & "grant") and then not F.Exists (Queue & "intent.json")
            and then not F.Exists (Queue & "request.json"), "worker busy");
      if Workspace_Busy then Wait_For_Workspace; return; end if;
      F.Create_Directory (Folder);
      Save (Folder & "/request.json", Data);
      Sign (Folder & "/grant", Grant);
      if Generation = 0 then
         if Managed (N) then
            declare
               Report : constant String := Root (N) & "/coverage/gcov-summary.txt";
               Source : constant String := T (Item.Source);
            begin
               Need (Ada_Quality.Checks.Source_Fingerprint (Root (N)) = Source
                     and then (Source_Only or else not Needs_Refresh (N, Report, Source))
                     and then Report_Hash (Report) = Item.Coverage, "assessment inputs changed during export");
               if not Source_Only then
                  Events.Follow (Incident_Dir, Parent_Key (N), Input_Key (N, Source), T (Item.Coverage), Job);
               end if;
            end;
         end if;
         Item.Original := B (Job);
         Item.Attempts := Increment (Item.Attempts);
         Item.Resumptions := 0;
      else
         Item.Resumptions := Increment (Item.Resumptions);
         Schedule_Retry (Item, Clock);
      end if;
      Item.Latest := B (Job);
      Save (Path, Encode (Item));
      Log ("signed project" & N'Image & " " & Job);
      Before := B (Read (State & "/coordinator.pulse"));
      Publish ("grant.sig");
      Publish ("grant");
      Published_Grant := True;
      Started := Clock;
      Publish ("request.json", "intent.json");
      declare
         Next_Report : Seconds := Started + 60;
         Pulse : U;
      begin
         loop
            Need (Can_Await_Start (Started, Clock, Expires), "first heartbeat missed grant observation window");
            Pulse := B (Read (State & "/coordinator.pulse"));
            exit when Pulse /= Before;
            if Clock >= Next_Report then
               Log ("waiting for assessment heartbeat project" & N'Image & " elapsed_s=" & Image (Clock - Started)
                    & " grant_expires=" & Image (Expires));
               Next_Report := Clock + 60;
            end if;
            delay 0.5;
         end loop;
      end;
      PID := B (Show ("MainPID"));
      Invocation := B (Show ("InvocationID"));
      Need (PID /= "0" and then Length (Invocation) = 32, "worker exited after first heartbeat");
      declare
         Estimate : constant Seconds := Sample_Delay (Started, Clock, Expires);
         Listen_At : constant Seconds := Clock + Estimate;
         Next_Check : Seconds := Listen_At + 5;
      begin
         Need (Estimate > 0, "insufficient time for fresh observations");
         Log ("assessment first heartbeat project" & N'Image & " elapsed_s=" & Image (Clock - Started)
              & " listen_after_s=" & Image (Estimate));
         --  Discard intermediate progress. Take a new baseline only after
         --  the estimated second inspection and demand a subsequent pulse.
         loop
            declare
               Remaining : constant Seconds := Inspection_Wait (Clock, Listen_At);
            begin
               exit when Remaining = 0;
               Need (Same_Worker, "worker stopped during second inspection");
               delay Duration (Remaining);
            end;
         end loop;
         Before := B (Read (State & "/coordinator.pulse"));
         while Read (State & "/coordinator.pulse") = T (Before) loop
            Need (Clock + 12 < Expires, "second heartbeat missed grant observation window");
            if Clock >= Next_Check then
               Need (Same_Worker, "worker stopped before fresh observations");
               Next_Check := Clock + 5;
            end if;
            delay 0.5;
         end loop;
      end;
      Need (Same_Worker, "worker changed before observation");
      Log ("collecting fresh observations for " & Job);
      declare
         --  The installed assessment worker accepts one timestamp for all
         --  components. Keep sampling while the model loads. A partial
         --  interval is never published, even when the probe finishes early.
         protected Samples is
            procedure Put (Data : U);
            entry Take (Data : out U);
            procedure Stop;
            function Done return Boolean;
         private
            Latest : U;
            Ready, Stopped : Boolean := False;
         end Samples;
         protected body Samples is
            procedure Put (Data : U) is
            begin
               Latest := Data;
               Ready := True;
            end Put;
            entry Take (Data : out U) when Ready is
            begin
               Data := Latest;
               Ready := False;
            end Take;
            procedure Stop is
            begin
               Stopped := True;
            end Stop;
            function Done return Boolean is (Stopped);
         end Samples;
         task Sampler;
         task body Sampler is
         begin
            while not Samples.Done loop
               declare
                  Data : constant U := B (Run (Tool ("capacity"),
                    [B (Config), B ("local-observe"), B (Root (N)), B ("6442450944"),
                     B (Image (Assessment_CPU_Slots))]));
               begin
                  Samples.Put (Data);
               end;
            end loop;
         exception
            when E : others =>
               Log (Ada.Exceptions.Exception_Message (E));
               Samples.Put (Null_Unbounded_String);
         end Sampler;
         function Current_Sample return U is
            Value : U;
         begin
            Samples.Take (Value);
            if Length (Value) > 0 and then not Recent (Num (Parse (T (Value)), "observed"), Clock) then
               Samples.Take (Value);
            end if;
            return Value;
         end Current_Sample;
      begin
         loop
            declare
               Bytes : constant String := Observe (N, Job, Folder, Current_Sample'Access);
            begin
               Need (Same_Worker, "worker changed during observation");
               if Bytes /= "" and then Fresh_For_Handoff (Num (Parse (Bytes), "observed"), Clock) then
                  Sign (Folder & "/observations.json", Bytes);
                  Need (Same_Worker, "worker changed before publication");
                  exit when Fresh_For_Handoff (Num (Parse (Bytes), "observed"), Clock);
                  F.Delete_File (Folder & "/observations.json.sig");
                  F.Delete_File (Folder & "/observations.json");
               end if;
               Need (Clock + 12 < Expires, "grant too short to refresh observations");
               Log ("refreshing expired observations for " & Job);
            end;
         end loop;
         Samples.Stop;
         Publish ("observations.json.sig");
         Publish ("observations.json");
         Publish ("request.json");
         Log ("submitted " & Job);
      exception
         when others =>
            Samples.Stop;
            raise;
      end;
      if C.Argument (1) = "--parallel" then F.Delete_File (Handoff & "exporting"); end if;
      if C.Argument (1) = "--parallel" then delay 5.0; end if;
      while Show ("MainPID") = T (PID) loop
         if C.Argument (1) = "--parallel" and then Generation = 0 and then Reserved (N, Job)
           and then Show ("MainPID") = T (PID)
         then
            Save (Handoff & "active-" & F.Simple_Name (Root (N)), Job);
            Save (Handoff & "worker", T (PID));
            Log ("project reservation verified, yielding coordinator lock for " & Job);
            return;
         end if;
         delay 5.0;
      end loop;
      Clean (Folder);
      Await_Quiet_Worker;
   exception
      when E : others =>
         if Published_Grant and then F.Exists (Queue & "grant") and then not F.Exists (Queue & "request.json") then
            Log ("assessment deferred project" & N'Image & " reason=" & Ada.Exceptions.Exception_Message (E));
            Withdraw (N, Job);
         end if;
         raise;
   end Submit;

   function Same_Reservation (Project : S.Stored_Entity; Holder, Deadline : String) return Boolean is
     (Project.Kind = S.Lease_Record and then not Project.Terminal and then Project.Generation = 1
      and then Hex (Holder) and then Project.State = Holder and then Seconds'Value (Deadline) > 0
      and then (Project.Payload = Deadline or else Project.Payload = Seconds'Image (0)));

   function Preflight_Closed
     (Journal, Aborted, Event : S.Stored_Entity; Proof, Receipt : String) return Boolean is
     (Hex (Proof) and then Journal.Kind = S.Journal_Record and then Journal.Terminal and then Journal.State = "ABORTED"
      and then Tail (Journal.Payload, Receipt'Length) = Receipt
      and then Journal.Internal_Id < Aborted.Internal_Id and then Aborted.Internal_Id < Event.Internal_Id
      and then Aborted.Kind = S.Event_Record and then Aborted.Terminal and then Aborted.State = "EXECUTING->QUEUED"
      and then Aborted.Payload = "cause=native preflight failed before invocation" & ASCII.LF & "evidence=" & Proof
      and then Event.Kind = S.Event_Record and then Event.Terminal and then Event.State = "QUEUED->SUPERSEDED"
      and then Event.Payload = "cause=reassess after native model enrollment" & ASCII.LF & "evidence=" & Proof);

   function Completed (Event : S.Stored_Entity; Work, Outcome : String) return Boolean is
     (Outcome in "VERIFIED" | "FAILED"
      and then Event.Kind = S.Event_Record and then Event.Terminal and then Event.State = "QUEUED->VERIFIED"
      and then Event.Payload = "cause=maintenance coordination pass completed" & ASCII.LF
        & "evidence=work:" & Work & ":" & Outcome);

   --  An older supervised job may have finished under a separate resumption
   --  grant. Only its original fenced reservation can still be outstanding.
   procedure Recover_Reservations is
      DB : S.Store;
      Status : R.Operation_Result;
      Leases, Events : S.Entity_Vectors.Vector;
      Loaded : Boolean := False;
      function Confirmed (Work : String) return Boolean is
         Prefix : constant String := "event:reconcile-failure:";
      begin
         if not Loaded then
            S.List (DB, S.Event_Record, Events, 100_000, Status);
            Check (Status);
            Loaded := True;
         end if;
         for Event of Events loop
            if Event.Terminal and then Event.State = "FAILURE_CONFIRMED" and then Event.Payload = Work
              and then Index (Event.Entity_Key, Prefix) = 1
              and then Hex (Slice (Event.Entity_Key, Prefix'Length + 1, Length (Event.Entity_Key)))
            then
               return True;
            end if;
         end loop;
         return False;
      end Confirmed;
      procedure Rejected_Repair (Lease : S.Stored_Entity; Job : String) is
         Rows : S.Entity_Vectors.Vector;
         Work : S.Schema.Work_Item;
         Project, Event, Abort_Event, Journal : S.Stored_Entity;
         Map : S.Schema.Dispatch;
         Pos : Positive := 1;
         Holder : constant String := Frames.Take (T (Lease.Payload), Pos);
         Deadline : constant String := Frames.Take (T (Lease.Payload), Pos);
         Fence : Seconds := Lease.Generation;
         Binding : U;

         function Found (Key : String; Row : out S.Stored_Entity) return Boolean is
         begin
            S.Read (DB, Key, Row, Status);
            if Status.Kind = R.Not_Found then return False; end if;
            Check (Status);
            return True;
         end Found;

         procedure Match (N : Positive) is
            Id : constant String := T (Work.Work_Id);
            Key : constant String := "project-execution:" & I.Canonical_Digest
              ([I.Text_Value (T (Work.Project.Quality_Database_Id)), I.Number_Value (Seconds (N)),
                I.Text_Value (Root (N))]);
            Model : constant String := Hash
              (Setting ("model") & ASCII.LF & Setting ("native" & Trim (N'Image)) & ASCII.LF
               & T (Work.Planned_Source_Fingerprint));
            Plan : U;
         begin
            if not Found ("event:" & Id & ":model-enrolled", Event)
              or else not Found ("event:" & Id & ":preflight-aborted", Abort_Event)
              or else not Found ("lease:" & Key, Project)
              or else not Same_Reservation (Project, Holder, Deadline)
              or else Project.Internal_Id <= Lease.Internal_Id or else Project.Internal_Id >= Abort_Event.Internal_Id
            then return; end if;
            Frames.Put (Plan, "local-observe");
            Frames.Put (Plan, Root (N));
            Frames.Put (Plan, Model);
            Frames.Put (Plan, "AGENT");
            if Binding /= Hash (T (Plan))
            then return; end if;
            S.Decoding.Read_Active_Dispatch (DB, T (Work.Global_Remediation), Map, Status);
            Check (Status);
            if not Map.Active or else Map.Work_Id /= Work.Work_Id then return; end if;
            declare
               Op : constant I.Operation_Id := I.Operation_Identity
                 ("model-runner-execution", I.Execution_Identity (T (Map.Dispatch_Id), 1));
               Proof : constant String := T (Tail (Event.Payload, 64));
               Receipt : constant String := ASCII.LF & "external_id=qm-execution-" & Trim (Op'Image)
                 & ASCII.LF & "diagnostic=" & Proof;
            begin
               if not Found ("journal:" & Trim (Op'Image), Journal)
                 or else not Preflight_Closed (Journal, Abort_Event, Event, Proof, Receipt)
                 or else Journal.Internal_Id <= Project.Internal_Id
               then return; end if;
            end;
            Need (Idle and then not F.Exists (Queue & "grant") and then not F.Exists (Queue & "intent.json")
                  and then not F.Exists (Queue & "request.json"), "assessment handoff active");
            --  The coordinator flock fences new scheduling. Release the project
            --  first so an interrupted cleanup can resume with its zero deadline.
            if Project.Payload = Deadline and then Seconds'Value (Deadline) > Clock then
               S.Capacity_Lease (DB, S.Check_Capacity, Job, Holder, Seconds'Value (Deadline), Fence, Status);
               Check (Status);
               S.Release_Lease (DB, Key, Holder, Project.Generation, Status);
               Check (Status);
            end if;
            S.Capacity_Lease (DB, S.Release_Capacity, Job, Holder, Seconds'Value (Deadline), Fence, Status);
            Check (Status);
            Log ("released rejected preflight reservation " & Job);
         end Match;
      begin
         for Budget in 1 .. 3 loop
            declare
               Raw : constant String := Frames.Take (T (Lease.Payload), Pos);
            begin
               if Seconds'Value (Raw) = 0 and then Budget /= 2 then return; end if;
            end;
         end loop;
         Binding := B (Frames.Take (T (Lease.Payload), Pos));
         if Pos <= Length (Lease.Payload) or else not Hex (T (Binding)) then return; end if;
         S.List (DB, S.Work_Item_Record, Rows, 100_000, Status);
         Check (Status);
         Need (Natural (Rows.Length) < 100_000, "incomplete preflight history");
         for Row of Rows loop
            if Row.Terminal and then Row.State = "SUPERSEDED" then
               S.Decoding.Decode_Work (Row, Work, Status);
               Check (Status);
               if Work.Project.Quality_Database_Id = Setting ("quality_id")
                 and then Work.Project.Quality_Project_Id in 1 .. 5
                 and then Work.Project.Canonical_Path = Root (Work.Project.Quality_Project_Id)
               then Match (Work.Project.Quality_Project_Id); end if;
            end if;
         end loop;
      end Rejected_Repair;
      procedure Inspect (Lease : S.Stored_Entity; Job : String) is
         Work : constant String := Work_Id (Job);
         Cycle, Row, Event : S.Stored_Entity;
         Item : S.Schema.Work_Item;
         Pos : Positive := 1;
         Fence : Seconds := Lease.Generation;
      begin
         S.Read (DB, "cycle:" & Job, Cycle, Status);
         if Status.Kind = R.Not_Found then
            if not F.Exists (Queue & "grant") then Rejected_Repair (Lease, Job); end if;
            return;
         end if;
         Check (Status);
         if Cycle.Kind /= S.Cycle_Record or else not Cycle.Terminal or else Cycle.State /= "VERIFIED" then
            return;
         end if;
         S.Read (DB, Work, Row, Status);
         Check (Status);
         if not Row.Terminal or else T (Row.State) not in "VERIFIED" | "FAILED" then return; end if;
         S.Decoding.Decode_Work (Row, Item, Status);
         Check (Status);
         if Item.Work_Id /= Work or else Item.Global_Remediation /= "assessment:" & Job
           or else Item.Project.Quality_Database_Id /= Setting ("quality_id")
           or else Item.Project.Quality_Project_Id not in 1 .. 5
           or else Item.Project.Canonical_Path /= Root (Item.Project.Quality_Project_Id)
         then return; end if;
         S.Read (DB, "event:" & Job & ":maintenance:completed", Event, Status);
         Check (Status);
         if not Completed (Event, Work, T (Row.State))
           or else (Row.State = "FAILED" and then not Confirmed (Work))
         then return; end if;
         declare
            Owner : constant String := Frames.Take (T (Lease.Payload), Pos);
            Raw : constant String := Frames.Take (T (Lease.Payload), Pos);
            Deadline : constant Seconds := Seconds'Value (Raw);
         begin
            Need (Idle, "worker not quiescent");
            S.Capacity_Lease (DB, S.Release_Capacity, Job, Owner, Deadline, Fence, Status);
            Check (Status);
            Log ("released completed assessment reservation " & Job);
         end;
      end Inspect;
   begin
      S.Open (DB, State & "/coordinator.db", True, Status, Require_Existing => True);
      Check (Status);
      Need (S.Identity (DB) = Setting ("coordinator"), "coordinator identity changed");
      S.List (DB, S.Lease_Record, Leases, 100_000, Status);
      Check (Status);
      for Lease of Leases loop
         if not Lease.Terminal and then Lease.Generation = 1 and then Length (Lease.Entity_Key) = 73
           and then Index (Lease.Entity_Key, "capacity:") = 1 and then Hex (Slice (Lease.Entity_Key, 10, 73))
         then
            Inspect (Lease, Slice (Lease.Entity_Key, 10, 73));
         end if;
      end loop;
      S.Close (DB, Status);
      Check (Status);
   exception
      when others =>
         if S.Is_Open (DB) then S.Close (DB, Status); end if;
         raise;
   end Recover_Reservations;

   function Expired_Original (Lease : S.Stored_Entity; Job : String; Now : Seconds) return Boolean is
      Pos : Positive := 1;
   begin
      if Lease.Kind /= S.Lease_Record or else Lease.Terminal or else Lease.Generation /= 1
        or else Lease.Entity_Key /= "capacity:" & Job or else not Hex (Job)
      then return False; end if;
      declare
         Owner : constant String := Frames.Take (T (Lease.Payload), Pos);
         Raw : constant String := Frames.Take (T (Lease.Payload), Pos);
         Deadline : constant Seconds := Seconds'Value (Raw);
      begin
         return Hex (Owner) and then Deadline'Image = Raw and then Deadline > 0 and then Deadline < Now;
      end;
   exception
      when Frames.Invalid | Constraint_Error => return False;
   end Expired_Original;

   --  Explain_Capacity authenticates the decision and checks for a lease in
   --  the same database snapshot. Missing evidence is never a refusal.
   function Refused (Reply : D.Document; Job : String; Issued, Expires : Seconds) return Boolean is
     (Num (Reply, "schema_version") = 1 and then Get (Reply, "command") = "resources show"
      and then Get (Reply, "job") = Job and then Num (Reply, "decided_at") in Issued .. Expires - 1
      and then Get (Reply, "decision") in "NOT_READY" | "STALE_EVIDENCE" | "RESOURCE_LIMIT"
      and then Num (Reply, "decision_fence") = 0
      and then Reply.Kind (Reply.Member (Reply.Root, "reservation")) = D.Null_Value);

   Stale_Cause : constant String := "source changed after measurement";
   function Measured (Event : S.Stored_Entity; Run : Natural) return Boolean is
     (Run > 0 and then Event.Kind = S.Event_Record and then Event.Terminal
      and then Event.State = "EXECUTING->AWAITING_ASSESSMENT"
      and then Event.Payload = "cause=assessment completed" & ASCII.LF & "evidence=assessment:" & Run'Image);
   function Stale_Result (Event : S.Stored_Entity; Source : String) return Boolean is
     (Event.Kind = S.Event_Record and then Event.Terminal and then Quality_Manager.Production.Hex (Source, 16)
      and then Event.State = "AWAITING_ASSESSMENT->INCONCLUSIVE"
      and then Event.Payload = "cause=" & Stale_Cause & ASCII.LF & "evidence=" & Source);

   function Incomplete (Event : S.Stored_Entity) return Boolean is
     (Event.Kind = S.Event_Record and then Event.Terminal
      and then Event.State = "EXECUTING->INCONCLUSIVE"
      and then Event.Payload = "cause=assessment evidence is incomplete" & ASCII.LF & "evidence=");

   function Same_Inputs (Marker, Source, Coverage, Dependencies : String) return Boolean is
      Prior : constant String := Source & Coverage;
   begin
      Need (Marker'Length in 80 | 144 and then Quality_Manager.Production.Hex (Marker, Marker'Length),
            "invalid incomplete assessment evidence");
      --  Legacy markers have no dependency evidence. Never infer a dependency change from absence.
      if Marker'Length = 80 then return Marker = Prior; end if;
      if Marker (Marker'First .. Marker'First + 79) /= Prior then return False; end if;
      Need (Hex (Dependencies), "missing dependency identity");
      return Marker = Prior & Dependencies;
   end Same_Inputs;

   function Still_Blocked (N : Positive; Marker, Source, Coverage : String) return Boolean is
     (Same_Inputs (Marker, Source, Coverage,
                   (if Marker'Length = 144 and then Ada.Strings.Fixed.Index (Marker, Source & Coverage) = 1
                    then Ada_Quality.Operation_Inputs.Dependencies (Root (N)) else "")));

   function Plan_Refusal (Event : S.Stored_Entity) return Boolean is
     (Event.Kind = S.Event_Record and then Event.Terminal and then Event.Generation = 1
      and then Event.State = "EXECUTING->NEEDS_INTERVENTION"
      and then Event.Payload = "cause=signed assessment plan changed" & ASCII.LF & "evidence=");

   function Initial_Dispatch (Event : S.Stored_Entity) return Boolean is
     (Event.Kind = S.Event_Record and then Event.Terminal and then Event.Generation = 1
      and then Event.State = "QUEUED->EXECUTING"
      and then Event.Payload = "cause=authoritative assessment dispatched" & ASCII.LF & "evidence=");

   function Lost_Heartbeat (Event : S.Stored_Entity) return Boolean is
     (Event.Kind = S.Event_Record and then Event.Terminal
      and then Event.State = "EXECUTING->NEEDS_INTERVENTION"
      and then Event.Payload = "cause=assessment heartbeat lost ownership" & ASCII.LF & "evidence=");

   function Refused_Open (Event : S.Stored_Entity) return Boolean is
     (Event.Kind = S.Event_Record and then Event.Terminal
      and then Event.State = "EXECUTING->NEEDS_INTERVENTION"
      and then Event.Payload = "cause=open database: database file is locked by another process"
        & ASCII.LF & "evidence=");

   --  Only an exact signed reconciliation receipt permits release of a failed
   --  job's original reservation. Unknown worker outcomes retain their fence.
   procedure Resolve
     (N : Positive; Item : in out Progress; Generation : out Seconds; Failed : out Natural;
      Inspect_Only : Boolean := False) is
      Job : constant String := T (Item.Original);
      Work : constant String := Work_Id (Job);
      DB : S.Store;
      Status : R.Operation_Result;
      Cycle, Row : S.Stored_Entity;
      procedure Read_Row (Name : String) is
      begin
         S.Read (DB, Name, Row, Status);
         Check (Status);
      end Read_Row;
      procedure Link_Verified is
         Parent : constant String := Parent_Key (N);
         Source : constant String := T (Item.Source);
         Inputs : constant String := Input_Key (N, Source);
         Report : constant String := T (Item.Coverage);
         File : constant String := Root (N) & "/coverage/gcov-summary.txt";
         Assessment : S.Schema.Work_Item;
         Event : S.Stored_Entity;
         Prefix : constant String := "cause=assessment completed" & ASCII.LF & "evidence=assessment:";
      begin
         if not Events.Following (Incident_Dir, Parent, Inputs, Report, Job) then return; end if;
         if Ada_Quality.Checks.Source_Fingerprint (Root (N)) /= Source or else Needs_Refresh (N, File, Source)
           or else Report_Hash (File) /= Report
         then
            Log ("assessment superseded before incident verification " & Job);
            return;
         end if;
         A.Verify_Exact (Spool & Job & "/grant", Key ("pub"), Setting ("operator"), Job, Status);
         Check (Status);
         S.Decoding.Decode_Work (Row, Assessment, Status);
         Check (Status);
         Need (Assessment.Work_Id = Work and then Assessment.Global_Remediation = "assessment:" & Job
               and then Assessment.Project.Canonical_Path = Root (N)
               and then Assessment.Project.Quality_Project_Id = N
               and then Assessment.Project.Quality_Database_Id = Setting ("quality_id"), "verified work mismatch");
         S.Read (DB, "event:" & Job & ":maintenance:completed", Event, Status);
         Check (Status);
         Need (Completed (Event, Work, "VERIFIED"), "missing completion evidence");
         S.Read (DB, "event:" & Work & ":maintenance:measured", Event, Status);
         Check (Status);
         Need (Index (Event.Payload, Prefix) = 1, "missing measured run");
         declare
            Run : constant Positive :=
              Positive'Value (Slice (Event.Payload, Prefix'Length + 1, Length (Event.Payload)));
         begin
            Need (Measured (Event, Run), "unconfirmed measured run");
            Events.Record_Progress (Incident_Dir, Parent, Inputs, Report, Job, Work, Run);
            Log ("verified preparation successor project" & N'Image & " assessment" & Run'Image & " job " & Job);
         end;
      end Link_Verified;
      procedure Finish_Inconclusive is
         Assessment : S.Schema.Work_Item;
      begin
         S.Decoding.Decode_Work (Row, Assessment, Status);
         Check (Status);
         Need (Assessment.Work_Id = Work and then Assessment.Global_Remediation = "assessment:" & Job
               and then Assessment.Project.Canonical_Path = Root (N), "inconclusive assessment mismatch");
         Read_Row ("event:" & Work & ":maintenance:blocked");
         Need (Incomplete (Row) or else Stale_Result (Row, T (Item.Source)),
               "inconclusive assessment requires review");
         Read_Row ("capacity:" & Job);
         Need (Row.Kind = S.Lease_Record and then Row.Terminal and then Idle, "assessment still active");
         --  Match Maintenance.Reconcile_Cycles for this job only. The work
         --  stays inconclusive until the evidence changes.
         if not Cycle.Terminal and then Cycle.State = "QUEUED" then
            S.Complete_Cycle
              (DB, "cycle:" & Job, Quality_Manager.Model.Queued, "event:" & Job & ":maintenance:completed",
               "maintenance coordination pass completed", "work:" & Work & ":INCONCLUSIVE", Status);
            Check (Status);
         else
            Need (Cycle.Terminal and then Cycle.State = "VERIFIED", "unexpected assessment cycle");
         end if;
         declare
            Encoded : U;
            Binding : O.Binding;
         begin
            S.Read_Operation_Binding (DB, I.Operation_Identity ("maintenance-assessment", Work),
                                      S.Producer_Request, Encoded, Status);
            Check (Status);
            O.Decode_Request (T (Encoded), Binding, Status);
            Check (Status);
            declare
               Doc : constant D.Document := Parse (T (Encoded));
               Request : constant D.Node := Doc.Member (Doc.Root, "request");
               Dependencies : constant String := Doc.As_String (Doc.Member (Request, "dependency_fingerprint"));
            begin
               Need (Hex (Dependencies) and then O.Source_Fingerprint (Binding) = Item.Source
                     and then Doc.As_Integer (Doc.Member (Request, "project_id")) = Long_Long_Integer (N)
                     and then Doc.As_String (Doc.Member (Request, "project_path")) = Root (N)
                     and then Doc.As_String (Doc.Member (Request, "database_identity")) = Setting ("quality_id"),
                     "incomplete producer binding differs");
               Save (Spool & "incomplete-" & Trim (N'Image), T (Item.Source) & T (Item.Coverage) & Dependencies);
            end;
         end;
         Log ("incomplete assessment " & Job & " retained pending new evidence");
      end Finish_Inconclusive;

      --  A planning retry can be refused before it runs. Account for every
      --  retry of this exact work generation before retiring its original.
      procedure Check_Resumptions (Revision : Seconds) is
         Count : Natural := 0;
         Latest : Boolean := False;
         procedure Inspect (File : F.Directory_Entry_Type) is
            Id : constant String := F.Simple_Name (File);
            Folder : constant String := Spool & Id;
            Path : constant String := Folder & "/request.json";
            Reply : U;
         begin
            if not Hex (Id) or else Hostkit.FS.Is_Link (Folder) or else not F.Exists (Path) then return; end if;
            declare
               Data : constant String := Read (Path);
               Doc : constant D.Document := Parse (Data);
            begin
               if not Doc.Has_Member (Doc.Root, "work") or else Get (Doc, "work") /= Work then return; end if;
               Need (Get (Doc, "action") = "resume-planning" and then Num (Doc, "generation") = Revision,
                     "unexpected planning operation");
               A.Verify_Exact (Folder & "/grant", Key ("pub"), Setting ("operator"), Id, Status);
               Check (Status);
               Verify_Request (N, Data, Read (Folder & "/grant"), T (Item.Source), Work, Revision, 0,
                               Archived => True);
               S.Explain_Capacity (DB, Id, Reply, Status);
               Check (Status);
               Need (Refused (Parse (T (Reply)), Id, Num (Doc, "issued"), Num (Doc, "expires")),
                     "planning admission unresolved");
               Count := Count + 1;
               Latest := Latest or else Item.Latest = Id;
            end;
         end Inspect;
      begin
         if Item.Resumptions = 0 then return; end if;
         F.Search (Spool, "*", [F.Directory => True, others => False], Inspect'Access);
         Need (Latest and then Count = Item.Resumptions, "incomplete planning retry history");
         Log ("verified refused planning attempts" & Count'Image & " for " & Job);
      end Check_Resumptions;

      procedure Retire_Stale (Current : String) is
         Folder : constant String := Spool & Job;
         Owner : constant String := Hash ("stale-planning/" & Job & "/" & Image (Clock));
         Assessment : S.Schema.Work_Item;
         Previous : constant S.Stored_Entity := Row;
         Fence : Seconds := 0;
         Held : Boolean := False;
         Settings : Quality_Manager.Config.Settings;
         Quality : Q.Adapter;
         Encoded : U;
         Binding : O.Binding;
         Receipt : O.Snapshot;
      begin
         Need (Quality_Manager.Production.Hex (Current, 16) and then Item.Source /= Current
               and then Previous.State = "AWAITING_ASSESSMENT" and then not Previous.Terminal
               and then Cycle.State = "QUEUED" and then not Cycle.Terminal,
               "unresolved planning handoff");
         Check_Resumptions (Previous.Generation);
         A.Verify_Exact (Folder & "/grant", Key ("pub"), Setting ("operator"), Job, Status);
         Check (Status);
         Verify_Request (N, Read (Folder & "/request.json"), Read (Folder & "/grant"),
                         T (Item.Source), "", 0, 0, Archived => True);
         S.Decoding.Decode_Work (Previous, Assessment, Status);
         Check (Status);
         Need (Assessment.Work_Id = Work and then Assessment.Global_Remediation = "assessment:" & Job
               and then Assessment.Project.Canonical_Path = Root (N)
               and then Assessment.Project.Quality_Project_Id = N
               and then Assessment.Project.Quality_Database_Id = Setting ("quality_id"), "stale assessment mismatch");
         S.Read_Operation_Binding (DB, I.Operation_Identity ("maintenance-assessment", Work),
                                   S.Producer_Request, Encoded, Status);
         Check (Status);
         O.Decode_Request (T (Encoded), Binding, Status);
         Check (Status);
         Need (O.Source_Fingerprint (Binding) = Item.Source, "original producer source differs");
         Read_Row ("journal:" & Trim (I.Operation_Identity ("maintenance-assessment", Work)'Image));
         Need (Row.Kind = S.Journal_Record and then Row.State = "COMMITTED", "uncommitted producer");
         Quality_Manager.Config.Load_Production (Config, "local-observe", Settings, Status);
         Check (Status);
         Q.Initialize (Quality, Setting ("quality"), T (Settings.Quality_Database),
                       Policy_Path => T (Settings.Quality_Policy));
         O.Lookup (Quality, Binding, Receipt, Status);
         Check (Status);
         Read_Row ("event:" & Work & ":maintenance:measured");
         Need (Receipt.State = O.Completed_State and then Measured (Row, Receipt.Run),
               "original measurement unconfirmed");
         if Inspect_Only then
            Read_Row ("capacity:" & Job);
            Need (Idle and then Row.Kind = S.Lease_Record, "assessment still active");
            if not Row.Terminal then
               Need (Expired_Original (Row, Job, Clock), "reservation live or replaced");
               Log ("expired original reservation for " & Job);
            end if;
            Log ("verified historical measurement" & Receipt.Run'Image & " for " & Job);
            return;
         end if;
         S.Acquire_Exclusive_Lease (DB, "active-coordinator", Owner, Clock, Clock + 300, Fence, Status);
         Check (Status);
         Held := True;
         Read_Row (Work);
         Need (Row.Generation = Previous.Generation and then Row.State = Previous.State
               and then Row.Payload = Previous.Payload and then not Row.Terminal
               and then Ada_Quality.Checks.Source_Fingerprint (Root (N)) = Current, "assessment changed");
         Read_Row ("capacity:" & Job);
         Need (Idle and then Row.Kind = S.Lease_Record and then not F.Exists (Queue & "grant")
               and then not F.Exists (Queue & "request.json") and then not F.Exists (Queue & "intent.json"),
               "assessment handoff active");
         if not Row.Terminal then
            Need (Expired_Original (Row, Job, Clock), "reservation live or replaced");
            declare
               Pos : Positive := 1;
               Holder : constant String := Frames.Take (T (Row.Payload), Pos);
               Raw : constant String := Frames.Take (T (Row.Payload), Pos);
               Deadline : constant Seconds := Seconds'Value (Raw);
               Original_Fence : Seconds := Row.Generation;
            begin
               --  The storage owner validates the complete sealed capacity record
               --  and checks generation, holder and deadline in its transaction.
               S.Capacity_Lease (DB, S.Release_Capacity, Job, Holder, Deadline, Original_Fence, Status);
               Check (Status);
               Read_Row ("capacity:" & Job);
               Need (Row.Terminal and then Row.Generation = Original_Fence, "stale reservation retained");
            end;
         end if;
         S.Transition_Work
           (DB, Work, Quality_Manager.Model.Awaiting_Assessment, Quality_Manager.Model.Inconclusive,
            "event:" & Work & ":maintenance:blocked", Stale_Cause, T (Item.Source), Status);
         Check (Status);
         Read_Row (Work);
         Finish_Inconclusive;
         S.Release_Lease (DB, "active-coordinator", Owner, Fence, Status);
         Held := False;
         Check (Status);
         Log ("retained historical measurement" & Receipt.Run'Image & " for " & Job & ", reassessing " & Current);
      exception
         when others =>
            if Held then S.Release_Lease (DB, "active-coordinator", Owner, Fence, Status); end if;
            raise;
      end Retire_Stale;

      --  Execute_Assessment refuses a changed signed plan before Establish_Evidence.
      --  Prove this was the original preflight, never a resumed or running operation.
      procedure Retire_Refusal is
         Folder : constant String := Spool & Job;
         Owner : constant String := Hash ("plan-refusal/" & Job & "/" & Image (Clock));
         Op : constant I.Operation_Id := I.Operation_Identity ("maintenance-assessment", Work);
         Prefix : constant String := "event:" & Work & ":maintenance:";
         Cause : constant String := "signed assessment refused before producer invocation";
         Assessment : S.Schema.Work_Item;
         Previous : constant S.Stored_Entity := Row;
         Retired : constant Boolean := Row.State = "SUPERSEDED";
         Fence : Seconds := 0;
         Held : Boolean := False;

         procedure Require_Absent (Name : String) is
         begin
            S.Read (DB, Name, Row, Status);
            Need (Status.Kind = R.Not_Found, "cannot rule out producer activity " & Name);
         end Require_Absent;
      begin
         Need (Item.Original = Item.Latest and then Item.Resumptions = 0
               and then Previous.Kind = S.Work_Item_Record and then Previous.Terminal = Retired
               and then (if Retired then Previous.Generation = 4
                         else Previous.State = "NEEDS_INTERVENTION" and then Previous.Generation = 3),
               "unexpected assessment history");
         S.Decoding.Decode_Work (Previous, Assessment, Status);
         Check (Status);
         Need (Assessment.Work_Id = Work and then Assessment.Global_Remediation = "assessment:" & Job
               and then Assessment.Project.Canonical_Path = Root (N)
               and then Assessment.Project.Quality_Project_Id = N
               and then Assessment.Project.Quality_Database_Id = Setting ("quality_id"), "plan refusal mismatch");
         A.Verify_Exact (Folder & "/grant", Key ("pub"), Setting ("operator"), Job, Status);
         Check (Status);
         Verify_Request (N, Read (Folder & "/request.json"), Read (Folder & "/grant"),
                         T (Item.Source), "", 0, 0, Archived => True);
         if not Inspect_Only then
            S.Acquire_Exclusive_Lease (DB, "active-coordinator", Owner, Clock, Clock + 300, Fence, Status);
            Check (Status);
            Held := True;
         end if;
         Read_Row (Work);
         Need (Row.Generation = Previous.Generation and then Row.State = Previous.State
               and then Row.Terminal = Previous.Terminal and then Row.Payload = Previous.Payload,
               "assessment changed during recovery");
         Read_Row (Prefix & "executing");
         Need (Initial_Dispatch (Row), "not an initial assessment");
         Read_Row (Prefix & "blocked");
         Need (Plan_Refusal (Row), "different intervention");
         Require_Absent ("journal:" & Trim (Op'Image));
         Require_Absent (Prefix & "measured");
         Read_Row ("capacity:" & Job);
         Need (Row.Kind = S.Lease_Record and then Row.Terminal and then Row.Generation = 1
               and then Idle and then not F.Exists (Queue & "grant") and then not F.Exists (Queue & "request.json")
               and then not F.Exists (Queue & "intent.json"), "assessment handoff active");
         Read_Row ("cycle:" & Job);
         Need (Row.Kind = S.Cycle_Record and then
               ((Row.State = "QUEUED" and then not Row.Terminal)
                or else (Row.State = "VERIFIED" and then Row.Terminal)),
               "unexpected assessment cycle");
         Cycle := Row;
         if Cycle.Terminal then
            Read_Row ("event:" & Job & ":maintenance:completed");
            Need (Row.Kind = S.Event_Record and then Row.Terminal and then Row.State = "QUEUED->VERIFIED"
                  and then (Row.Payload = "cause=maintenance coordination pass completed" & ASCII.LF
                            & "evidence=work:" & Work & ":NEEDS_INTERVENTION"
                            or else (Retired and then Row.Payload = "cause=maintenance coordination pass completed"
                                     & ASCII.LF & "evidence=work:" & Work & ":SUPERSEDED")),
                  "different cycle outcome");
         end if;
         if Retired then
            Read_Row (Prefix & "plan-refused");
            Need (Row.Kind = S.Event_Record and then Row.Terminal and then Row.State = "NEEDS_INTERVENTION->SUPERSEDED"
                  and then Row.Payload = "cause=" & Cause & ASCII.LF & "evidence=" & Job, "different retirement");
         end if;
         if Inspect_Only then
            Log ("verified pre-dispatch plan refusal for " & Job);
            return;
         end if;
         if not Retired then
            S.Transition_Work
              (DB, Work, Quality_Manager.Model.Needs_Intervention, Quality_Manager.Model.Superseded,
               Prefix & "plan-refused", Cause, Job, Status);
            Check (Status);
         end if;
         if not Cycle.Terminal then
            S.Complete_Cycle
              (DB, "cycle:" & Job, Quality_Manager.Model.Queued, "event:" & Job & ":maintenance:completed",
               "maintenance coordination pass completed", "work:" & Work & ":SUPERSEDED", Status);
            Check (Status);
         end if;
         S.Release_Lease (DB, "active-coordinator", Owner, Fence, Status);
         Check (Status);
         Held := False;
         Schedule_Retry (Item, Clock);
         Log ("superseded refused assessment " & Job & ", scheduling fresh plan for project" & N'Image);
      exception
         when others =>
            if Held then S.Release_Lease (DB, "active-coordinator", Owner, Fence, Status); end if;
            raise;
      end Retire_Refusal;

      procedure Finish_Expired is
         package AQ renames Ada_Quality.Storage;
         package Ops renames AQ.Operations;
         package AO renames Ops.O;
         use type AO.Operation_State, AO.Assessment_Scope, AO.Project_Id;
         Assessment : S.Schema.Work_Item;
         Encoded : U;
         Binding : O.Binding;
         Store : AQ.Store;
         Id : AO.Operation_Id;
         Worker : AO.Worker_Id;
         Head : Ops.Snapshot;
         Refused : Boolean;
      begin
         S.Decoding.Decode_Work (Row, Assessment, Status);
         Check (Status);
         Need (Assessment.Work_Id = Work and then Assessment.Global_Remediation = "assessment:" & Job
               and then Assessment.Project.Canonical_Path = Root (N)
               and then Assessment.Project.Quality_Project_Id = N
               and then Assessment.Project.Quality_Database_Id = Setting ("quality_id"), "blocked assessment mismatch");
         Need ((not Cycle.Terminal and then Cycle.State = "QUEUED")
               or else (Cycle.Terminal and then Cycle.State = "VERIFIED"), "unexpected assessment cycle");
         Read_Row ("event:" & Work & ":maintenance:blocked");
         if Plan_Refusal (Row) then
            Read_Row (Work);
            Retire_Refusal;
            return;
         end if;
         Refused := Refused_Open (Row);
         Need (Refused or else Lost_Heartbeat (Row), "intervention requires review");
         Read_Row ("capacity:" & Job);
         Need (Row.Kind = S.Lease_Record and then Row.Terminal and then Idle, "assessment still active");
         S.Read_Operation_Binding (DB, I.Operation_Identity ("maintenance-assessment", Work),
                                   S.Producer_Request, Encoded, Status);
         Check (Status);
         O.Decode_Request (T (Encoded), Binding, Status);
         Check (Status);
         declare
            Doc : constant D.Document := Parse (T (Encoded));
            Request : constant D.Node := Doc.Member (Doc.Root, "request");
         begin
            Need (AO.Parse_Operation_Id (Doc.As_String (Doc.Member (Request, "operation")), Id)
                  and then AO.Parse_Worker_Id ("qm-recovery-" & Job (1 .. 16), Worker), "invalid recovery identity");
         end;
         if Refused then
            --  Never infer absence from the diagnostic. Bind the original
            --  signed request to an invoking journal and inspect the owner
            --  while the coordinator and producer both exclude writers.
            declare
               Folder : constant String := Spool & Job;
               Op : constant String := Trim (I.Operation_Identity ("maintenance-assessment", Work)'Image);
               Caller : constant String := "qm:" & S.Identity (DB) & ":assessment:" & Op;
               Prefix : constant String := "kind=authoritative-assessment-v2" & ASCII.LF & "intent=";
               First : constant Positive := Prefix'Length + 1;
            begin
               Need (Item.Original = Item.Latest and then Item.Resumptions = 0
                     and then Row.Generation = 1 and then not F.Exists (Queue & "grant")
                     and then not F.Exists (Queue & "intent.json"), "unresolved assessment handoff");
               A.Verify_Exact (Folder & "/grant", Key ("pub"), Setting ("operator"), Job, Status);
               Check (Status);
               Verify_Request (N, Read (Folder & "/request.json"), Read (Folder & "/grant"),
                               T (Item.Source), "", 0, 0, Archived => True);
               Read_Row ("journal:" & Op);
               Need (Row.Kind = S.Journal_Record and then Row.State = "INVOKING" and then not Row.Terminal
                     and then Index (Row.Payload, Prefix) = 1 and then Length (Row.Payload) >= First + 64
                     and then Element (Row.Payload, First + 64) = ASCII.LF
                     and then Hex (Slice (Row.Payload, First, First + 63))
                     and then O.Matches
                       (Binding, Assessment.Project, Caller, "qm:" & Op & ":" & Slice (Row.Payload, First, First + 63),
                        T (Item.Source), Setting ("quality_policy"), Setting ("toolchain")),
                     "unconfirmed producer invocation");
               AQ.Open (Store, State & "/quality.db", Create_If_Missing => False);
               begin
                  Need (Ops.Database_Identity (Store) = Setting ("quality_id"), "quality database changed");
                  Head := Ops.Lookup (Store, Id);
                  Need (not Head.Found and then Idle, "producer operation exists or worker active");
                  if not Cycle.Terminal then
                     S.Complete_Cycle
                       (DB, "cycle:" & Job, Quality_Manager.Model.Queued, "event:" & Job & ":maintenance:completed",
                        "maintenance coordination pass completed", "work:" & Work & ":NEEDS_INTERVENTION", Status);
                     Check (Status);
                  end if;
               exception
                  when others => AQ.Close (Store); raise;
               end;
               AQ.Close (Store);
               Schedule_Retry (Item, Clock);
               Log ("confirmed absent operation after database lock, scheduled fresh assessment " & Job);
               return;
            end;
         end if;
         AQ.Open (Store, State & "/quality.db", Create_If_Missing => False);
         begin
            Need (Ops.Database_Identity (Store) = Setting ("quality_id"), "quality database changed");
            Head := Ops.Lookup (Store, Id);
            Need (Head.Found and then Head.Run_Id > 0 and then AO.Image (Head.Digest) = O.Digest (Binding)
                  and then Head.Request.Project = AO.Project_Id (N) and then Head.Request.Project_Path = Root (N)
                  and then Head.Request.Scope = AO.Registered_Source
                  and then Head.Request.Source_Fingerprint = Item.Source, "expired assessment binding differs");
            --  Claim checks expiry atomically. A live lease must never be displaced.
            if Head.State in AO.Running | AO.Recovering then
               Head := Ops.Claim (Store, Id, Worker, Seconds => 300);
               Need (Head.State = AO.Recovering, "unexpected recovery state");
               Head := Ops.Cancel (Store, Id, Worker, Head.Fence, "assessment heartbeat lost ownership");
            end if;
            Need (Head.State = AO.Cancelled, "unresolved assessment outcome");
         exception
            when others => AQ.Close (Store); raise;
         end;
         AQ.Close (Store);
         if not Cycle.Terminal then
            S.Complete_Cycle
              (DB, "cycle:" & Job, Quality_Manager.Model.Queued, "event:" & Job & ":maintenance:completed",
               "maintenance coordination pass completed", "work:" & Work & ":NEEDS_INTERVENTION", Status);
            Check (Status);
         end if;
         Schedule_Retry (Item, Clock);
         Log ("retained cancelled assessment" & Head.Run_Id'Image & " and scheduled reassessment");
      end Finish_Expired;

      procedure Release_Failure is
         Pos : Positive := 1;
         Fence, Deadline : Seconds;
         Owner : U;
      begin
         Read_Row ("event:reconcile-failure:" & T (Item.Latest));
         Need (Row.Kind = S.Event_Record and then Row.Terminal and then Row.State = "FAILURE_CONFIRMED"
               and then Row.Payload = Work, "failure receipt missing");
         Read_Row ("capacity:" & Job);
         Need (Row.Kind = S.Lease_Record and then Row.Generation = 1, "reservation generation differs");
         if Row.Terminal then return; end if;
         Owner := B (Frames.Take (T (Row.Payload), Pos));
         declare
            Raw : constant String := Frames.Take (T (Row.Payload), Pos);
         begin
            Deadline := Seconds'Value (Raw);
         end;
         Fence := Row.Generation;
         Need (Idle, "worker not quiescent");
         S.Capacity_Lease (DB, S.Release_Capacity, Job, T (Owner), Deadline, Fence, Status);
         Check (Status);
         Read_Row ("capacity:" & Job);
         Need (Row.Terminal, "reservation retained");
         Log ("Released confirmed failed assessment reservation project" & N'Image & " job=" & Job
              & " confirmation=" & T (Item.Latest));
      end Release_Failure;
      procedure Inspect_Owner is
         Settings : Quality_Manager.Config.Settings;
         Quality : Q.Adapter;
         Encoded : U;
         Binding : O.Binding;
         Receipt : O.Snapshot;
      begin
         S.Read_Operation_Binding (DB, I.Operation_Identity ("maintenance-assessment", Work),
                                   S.Producer_Request, Encoded, Status);
         Check (Status);
         O.Decode_Request (T (Encoded), Binding, Status);
         Check (Status);
         Quality_Manager.Config.Load_Production (Config, "local-observe", Settings, Status);
         Check (Status);
         Q.Initialize (Quality, Setting ("quality"), T (Settings.Quality_Database),
                       Policy_Path => T (Settings.Quality_Policy));
         O.Lookup (Quality, Binding, Receipt, Status);
         Check (Status);
         Need (Receipt.State = O.Failed_State and then Receipt.Run > 0, "producer outcome unresolved");
         Failed := Receipt.Run;
      end Inspect_Owner;
   begin
      Generation := 0;
      Failed := 0;
      S.Open (DB, State & "/coordinator.db", not Inspect_Only, Status, Require_Existing => True);
      Check (Status);
      Need (S.Identity (DB) = Setting ("coordinator"), "coordinator identity changed");
      S.Read (DB, "cycle:" & Job, Cycle, Status);
      if Inspect_Only then
         Check (Status);
         Read_Row (Work);
         if T (Row.State) in "NEEDS_INTERVENTION" | "SUPERSEDED" then
            Retire_Refusal;
         else
            Need (Cycle.Kind = S.Cycle_Record and then Cycle.State = "QUEUED" and then not Cycle.Terminal
                  and then Row.Kind = S.Work_Item_Record and then Row.State = "AWAITING_ASSESSMENT"
                  and then not Row.Terminal, "no pending planning step");
            Retire_Stale (Ada_Quality.Checks.Source_Fingerprint (Root (N)));
         end if;
         S.Close (DB, Status);
         Check (Status);
         return;
      elsif Status.Kind = R.Not_Found then
         S.Read (DB, Work, Row, Status);
         Need (Status.Kind = R.Not_Found, "orphan work");
         S.Read (DB, "capacity:" & Job, Row, Status);
         Need (Status.Kind = R.Not_Found or else (Status.Kind = R.Success and then Row.Terminal),
               "outstanding reservation");
         if Status.Kind = R.Not_Found and then Item.Original = Item.Latest then
            Defer_Admission (Item, Clock);
            Log ("project" & N'Image & " not admitted, retry after " & Image (Item.Retry_At));
         end if;
      else
         Check (Status);
         Read_Row (Work);
         Need (Row.Kind = S.Work_Item_Record and then Cycle.Kind = S.Cycle_Record, "unexpected record");
         if Row.State = "INCONCLUSIVE" then
            Finish_Inconclusive;
         elsif Row.State = "NEEDS_INTERVENTION" then
            Finish_Expired;
         elsif Row.State = "SUPERSEDED" then
            --  Restart after committing the retirement but before saving progress.
            Retire_Refusal;
         elsif Cycle.Terminal and then Cycle.State = "VERIFIED" then
            if Row.Terminal and then Row.State = "FAILED" then
               Release_Failure;
               Schedule_Retry (Item, Clock);
            else
               Need (Row.Terminal and then Row.State = "VERIFIED", "work requires review");
               Link_Verified;
               Item.Attempts := 0;
               Item.Backoff := 0;
               Item.Retry_At := 0;
               Log ("verified " & Job);
            end if;
         else
            Need (not Cycle.Terminal and then Cycle.State = "QUEUED" and then not Row.Terminal
                  and then T (Row.State) in "EXECUTING" | "AWAITING_ASSESSMENT", "cannot resume cycle");
            if Row.State = "EXECUTING" then
               Generation := Row.Generation;
               Inspect_Owner;
            else
               declare
                  Current : constant String := Ada_Quality.Checks.Source_Fingerprint (Root (N));
               begin
                  if Current = Item.Source then Generation := Row.Generation;
                  else Retire_Stale (Current);
                  end if;
               end;
            end if;
         end if;
      end if;
      S.Close (DB, Status);
      Check (Status);
      if Generation = 0 then
         Item.Original := B ("");
         Item.Latest := B ("");
         Item.Resumptions := 0;
      end if;
   exception
      when others =>
         if S.Is_Open (DB) then S.Close (DB, Status); end if;
         raise;
   end Resolve;

   function Due (Item : Progress; Source, Coverage : String; Now : Seconds := Clock) return Boolean is
     (if Item.Original /= "" then Now >= Item.Retry_At
      elsif Item.Source /= Source then True
      elsif Item.Backoff > 0 then Now >= Item.Retry_At
      else Item.Attempts > 0 or else Item.Coverage /= Coverage);

   --  A repeated failure reconciliation must still have the same failed
   --  producer and signed work binding. Never replay an old dispatch.
   procedure Check_Reconciliation
     (N : Positive; Item : Progress; Generation : Seconds; Failed : Natural)
   is
      Folder : constant String := Spool & T (Item.Latest);
      Status : R.Operation_Result;
   begin
      if Failed = 0 or else Item.Resumptions = 0 then return; end if;
      Need (Generation > 0 and then Item.Original /= "" and then Item.Latest /= Item.Original,
            "unbound reconciliation");
      A.Verify_Exact (Folder & "/grant", Key ("pub"), Setting ("operator"), T (Item.Latest), Status);
      Check (Status);
      Verify_Request (N, Read (Folder & "/request.json"), Read (Folder & "/grant"),
                      T (Item.Source), Work_Id (T (Item.Original)), Generation, Failed, Archived => True);
      Log ("retrying failure reconciliation for run" & Failed'Image);
   end Check_Reconciliation;

   procedure Investigate (N : Positive; Source : String; Prior : Inc.Incident) is
      use type Inc.Routing;
      Event : constant String := Hash (Inc.Encode (Prior));
      Path : constant String := Spool & "incident-plan-" & Event;
   begin
      if Inc.Next_Action (Prior) /= Inc.Investigate or else F.Exists (Path)
        or else not Profile.Has_Member (Profile.Root, "incident_planner_sha")
      then return; end if;
      declare
         Digest : constant String := Setting ("incident_planner_sha");
         Planner : constant String := Home & "/.local/lib/quality-manager/automatic/incident-plan-" & Digest (1 .. 12);
      begin
         Need (Hex (Digest) and then not Hostkit.FS.Is_Link (Planner), "invalid investigation planner");
         Pin (Planner, Digest);
         declare
            Data : constant String := Run
              (Launcher, [B (Planner), B (Root (N)), B (Source), B (Event)], 600);
            Split : constant Natural := Ada.Strings.Fixed.Index (Data, "" & ASCII.LF);
         begin
            Need (Data'Length <= 4_096 and then Split = 81
                  and then Data (1 .. 80) = "proposal=sha256:" & Hash (Data (82 .. Data'Last))
                  and then Ada.Strings.Fixed.Index (Data, ASCII.LF & "incident=" & Event & ASCII.LF) > 0
                  and then Ada.Strings.Fixed.Index (Data, ASCII.LF & "source=" & Source & ASCII.LF) > 0
                  and then Ada_Quality.Checks.Source_Fingerprint (Root (N)) = Source,
                  "stale or invalid incident proposal");
            Events.Propose (Incident_Dir, Prior, Data);
            Log ("investigation proposed for project" & N'Image & " incident " & Event & " " & Data (1 .. 80));
         end;
      end;
   end Investigate;

   subtype Project_Number is Positive range 1 .. 5;
   subtype Served_Set is String (Project_Number);
   type Project_Sizes is array (Project_Number) of Natural;

   --  The last inventory is a cost hint only. Unknown projects get a
   --  discovery turn. No inventory value can make an ineligible job ready.
   function Estimate_Size (Report : String) return Positive is
      Prefix : constant String := ASCII.LF & "total=";
      Start : constant Natural := Ada.Strings.Fixed.Index (Report, Prefix);
      First : constant Positive := Start + Prefix'Length;
      Last : Natural;
   begin
      if Start = 0 or else First > Report'Last then return 1; end if;
      Last := Ada.Strings.Fixed.Index (Report, "" & ASCII.LF, First);
      if Last <= First then return 1; end if;
      return Positive'Value (Report (First .. Last - 1));
   exception
      when Constraint_Error => return 1;
   end Estimate_Size;

   --  Pick the smallest eligible inventory once per round. Persist the
   --  turn before collecting so repeated failures also yield to larger jobs.
   procedure Choose_Project
     (Sizes : Project_Sizes; First : Project_Number; Served : in out Served_Set; Choice : out Natural) is
   begin
      Choice := 0;
      if (for all N in Project_Number => Sizes (N) = 0) then return; end if;
      if (for all N in Project_Number => Sizes (N) = 0 or else Served (N) = '1') then
         Served := [others => '0'];
      end if;
      for J in 0 .. 4 loop
         declare
            N : constant Project_Number := (First + J - 1) mod 5 + 1;
         begin
            if Sizes (N) > 0 and then Served (N) = '0'
              and then (Choice = 0 or else Sizes (N) < Sizes (Choice))
            then
               Choice := N;
            end if;
         end;
      end loop;
      Served (Choice) := '1';
   end Choose_Project;

   --  Independent of the coordinator databases. Only publish a still-current
   --  coverage summary. The coordinator always reads it back under its lock.
   function Current_Backlog return Quality_Manager.Backlog.Snapshot is
     (if Quality_Manager.Backlog.Enabled then Quality_Manager.Backlog.Load else (others => <>));

   procedure Prepare is
      Backlog : constant Quality_Manager.Backlog.Snapshot := Current_Backlog;
      Cursor : constant String := Spool & "coverage-cursor";
      Rounds : constant String := Spool & "coverage-served";
      Served : Served_Set := [others => '0'];
      Sizes : Project_Sizes := [others => 0];
      Sources : array (Project_Number) of U;
      Choice : Natural;
      First : constant Positive := (if F.Exists (Cursor) then Positive'Value (Read (Cursor)) else 1);
   begin
      Need (First <= 5, "invalid coverage cursor");
      if F.Exists (Rounds) then
         declare
            Raw : constant String := Read (Rounds);
         begin
            if Raw'Length = Served'Length and then (for all Ch of Raw => Ch in '0' | '1') then
               Served := Raw;
            end if;
         end;
      end if;
      if Workspace_Busy or else not F.Exists (Spool & "coverage-enabled") then return; end if;
      if Assessment_Turn or else Repair_Probe_Waiting then
         Log ("coverage deferred for pending assessment export or repair probe");
         return;
      end if;
      for J in 0 .. 4 loop
         declare
            N : constant Positive := (First + J - 1) mod 5 + 1;
            Path : constant String := Root (N) & "/coverage/gcov-summary.txt";
         begin
            if not Quality_Manager.Backlog.May_Inspect (Backlog, N) then
               Log ("Coverage discovery paused for project" & N'Image & " while earlier issues remain");
            elsif Backlog.Required (N) /= Queue_Policy.Full then
               Log ("Coverage deferred project" & N'Image & " evidence=" & Backlog.Required (N)'Image);
            elsif Managed (N) and then Preparing_Allowed (N) then
               declare
                  Source : constant String := Ada_Quality.Checks.Source_Fingerprint (Root (N));
               begin
                  if Quality_Manager.Production.Hex (Source, 16) and then Needs_Refresh (N, Path, Source) then
                     declare
                        Parent : constant String := Parent_Key (N);
                        Prior : constant Inc.Incident := Events.Load (Incident_Dir, Parent);
                     begin
                        if Inc.Due (Prior, Parent, Input_Key (N, Source), Clock) then
                           Sources (N) := B (Source);
                           Sizes (N) := (if F.Exists (Path) then Estimate_Size (Read (Path)) else 1);
                        else
                           Try_Investigation (N, Source, Prior);
                           Log ("incident pending project" & N'Image & " " & Inc.Next_Action (Prior)'Image
                                & " since " & Image (Prior.First) & " check=" & Image (Prior.Next_Check));
                        end if;
                     end;
                  end if;
               end;
            end if;
         end;
      end loop;
      Choose_Project (Sizes, First, Served, Choice);
      if Choice = 0 or else Assessment_Turn or else Repair_Probe_Waiting or else Workspace_Busy then return; end if;
      declare
         Path : constant String := Root (Choice) & "/coverage/gcov-summary.txt";
         Source : constant String := T (Sources (Choice));
      begin
         if not Preparing_Allowed (Choice) or else Ada_Quality.Checks.Source_Fingerprint (Root (Choice)) /= Source
           or else not Needs_Refresh (Choice, Path, Source)
         then return; end if;
         Save (Rounds, Served);
         Save (Cursor, Positive'Image (Choice mod 5 + 1));
         Log ("coverage turn project" & Choice'Image & " estimated lines" & Sizes (Choice)'Image);
         Refresh (Choice, Source, Path, Report_Hash (Path));
      end;
   end Prepare;

   function Interrupted (Result : String) return Boolean is
     (Result in "timeout" | "watchdog" | "oom-kill" | "signal" | "core-dump");

   function Elapsed_Grant (Issued, Expires, Now : Seconds) return Boolean is
     (Expires > Issued and then Expires - Issued = 18_000 and then Now >= Expires);

   --  Called by systemd before the private runtime directory is removed.
   --  A retry goes through all initial checks and never replays a command.
   procedure Recover_Unit (Name : String) is
      Result : constant String := Ada.Environment_Variables.Value ("SERVICE_RESULT", "");
      Runtime : constant String := Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR");
      Path : constant String := Runtime & "/" & Name & "/repair.json";
      Retry : Boolean := Interrupted (Result);
      Ordinary : constant Boolean :=
        (for some N in 1 .. 5 => Name = "quality-manager-low-risk-" & F.Simple_Name (Root (N)));
   begin
      Need (Ordinary or else Name in "quality-manager-automatic" | "quality-manager-prepare", "unknown unit");
      Need (Runtime /= "" and then Runtime (Runtime'First) = '/' and then Result /= "", "missing service context");
      if Ordinary and then F.Exists (Path & ".sig") then
         declare
            Data : constant String := Read (Path);
            Doc : constant D.Document := Parse (Data);
            Status : R.Operation_Result;
         begin
            A.Verify_Exact (Path, Key ("pub"), Setting ("operator"), Hash (Data), Status);
            Check (Status);
            Need (Get (Doc, "kind") = "low-risk-repair-v1" and then Num (Doc, "schema_version") = 1
                  and then Hex (Get (Doc, "work")), "wrong repair delegation");
            if Elapsed_Grant (Num (Doc, "issued"), Num (Doc, "expires"), Clock) then
               Log ("expired delegation, requesting full revalidation " & Get (Doc, "work"));
               Retry := True;
            end if;
         end;
      end if;
      if Retry then
         Need (Run ("/usr/bin/systemctl", [B ("--user"), B ("--no-block"), B ("start"),
               B ("quality-manager-retry@" & Name & ".timer")]) = "", "retry scheduling failed");
         Log ("scheduled reconciliation for " & Name & " after " & Result);
      end if;
   end Recover_Unit;

   --  A rejected operation cannot be reused under a different native
   --  policy. Consume its terminal event with the next durable grant.
   function Enrollment_Event (N : Positive; Source : String) return U is
      DB : S.Store;
      Rows : S.Entity_Vectors.Vector;
      Work : S.Schema.Work_Item;
      Event : S.Stored_Entity;
      Status : R.Operation_Result;
      Newest : Natural := 0;
      Answer : U;
   begin
      S.Open (DB, State & "/coordinator.db", False, Status, Require_Existing => True);
      Check (Status);
      Need (S.Identity (DB) = Setting ("coordinator"), "wrong enrollment coordinator");
      S.List (DB, S.Work_Item_Record, Rows, 100_000, Status);
      Check (Status);
      Need (Natural (Rows.Length) < 100_000, "incomplete enrollment scan");
      for Row of Rows loop
         if Row.Terminal and then Row.State = "SUPERSEDED" then
            S.Decoding.Decode_Work (Row, Work, Status);
            Check (Status);
            if Work.Project.Canonical_Path = Root (N) and then Work.Project.Quality_Project_Id = N
              and then Work.Planned_Source_Fingerprint = Source
            then
               S.Read (DB, "event:" & T (Work.Work_Id) & ":model-enrolled", Event, Status);
               if Status.Kind /= R.Not_Found then
                  Check (Status);
                  Need (Event.Kind = S.Event_Record and then Event.Terminal
                        and then Event.State = "QUEUED->SUPERSEDED", "invalid model enrollment event");
                  if Event.Internal_Id > Newest then
                     Newest := Event.Internal_Id;
                     Answer := B (Hash (T (Event.Entity_Key) & ASCII.LF & T (Event.Payload)));
                  end if;
               end if;
            end if;
         end if;
      end loop;
      S.Close (DB, Status);
      Check (Status);
      return Answer;
   exception
      when others =>
         if S.Is_Open (DB) then S.Close (DB, Status); end if;
         raise;
   end Enrollment_Event;

   function Reconciliation_Due
     (Generation : Seconds; Failed : Natural; Retry_At, Now : Seconds) return Boolean is
     (Generation > 0 and then Failed > 0 and then Retry_At <= Now);

   --  Complete the owner handoff while the serial driver still owns the
   --  coordinator lock. A different project's turn must not strand capacity.
   procedure Settle (N : Positive; Path : String; Item : in out Progress; Allow_Close : Boolean) is
      Generation : Seconds;
      Failed : Natural;
      Original : constant String := T (Item.Original);
      Previous : constant U := Item.Latest;
      procedure Refresh is
      begin
         Need (Idle and then not F.Exists (Queue & "grant") and then not F.Exists (Queue & "intent.json")
               and then not F.Exists (Queue & "request.json"), "assessment handoff active");
         Resolve (N, Item, Generation, Failed);
         Save (Path, Encode (Item));
      end Refresh;
   begin
      if Original = "" then return; end if;
      Refresh;
      if Failed = 0 then return; end if;
      Log ("Assessment failed project" & N'Image & " run" & Failed'Image & " job=" & Original
           & " generation=" & Image (Generation) & " release requires signed failure confirmation");
      if not Allow_Close or else not Reconciliation_Due (Generation, Failed, Item.Retry_At, Clock) then
         Log ("Failure reconciliation pending job=" & Original & " retry_after=" & Image (Item.Retry_At));
         return;
      end if;
      if Workspace_Busy then Wait_For_Workspace; return; end if;
      Check_Reconciliation (N, Item, Generation, Failed);
      Submit (N, Path, Item, Generation, Failed);
      if Previous = Item.Latest then return; end if;
      --  Resolve checks the terminal cycle and the exact FAILURE_CONFIRMED
      --  receipt before releasing the original, generation-fenced reservation.
      Refresh;
      if Item.Original /= "" then
         Log ("Failure confirmation incomplete project" & N'Image & " job=" & Original
              & " retry_after=" & Image (Item.Retry_At));
      end if;
   end Settle;

   procedure Settle_Pending is
   begin
      if not Idle or else Signed_Repair_Pending or else F.Exists (Queue & "grant")
        or else F.Exists (Queue & "intent.json") or else F.Exists (Queue & "request.json")
      then
         Log ("Settlement deferred while signed work is active");
         return;
      end if;
      Recover_Reservations;
      for N in 1 .. 5 loop
         declare
            Path : constant String := Spool & "state-" & Trim (N'Image);
         begin
            if F.Exists (Path) then
               declare
                  Item : Progress := Decode (Read (Path));
               begin
                  if Item.Original /= "" then
                     Settle (N, Path, Item, Allow_Close => True);
                  end if;
               end;
            end if;
         exception
            when E : others =>
               Log ("Settlement deferred project" & N'Image & " reason=" & Ada.Exceptions.Exception_Message (E));
               exit when not Idle or else F.Exists (Queue & "grant");
         end;
      end loop;
   end Settle_Pending;

   procedure Tick is
      Backlog : Quality_Manager.Backlog.Snapshot;
      Waiting : Boolean := False;
      Generation : Seconds;
      Failed : Natural;
      Path : constant String := Spool & "cursor";
      Cursor : constant String := (if F.Exists (Path) then Read (Path) else "1");
      First : Positive := Positive'Value (Cursor);
      Had_Error : Boolean := False;
      Found_Grant : constant Boolean := F.Exists (Queue & "grant");
   begin
      Need (First <= 5, "invalid cursor");
      if not Idle and then (not Found_Grant or else F.Exists (Queue & "request.json")) then
         --  A successful dispatch starts post-dispatch database capture.
         --  Leave that to the next timer pass while the worker is active.
         if C.Argument (1) = "--dispatch" then raise Worker_Draining; end if;
         Log ("worker busy");
         return;
      end if;
      --  Check again under flock. A planner may have signed while this tick
      --  waited for the coordinator. Its remaining stages need the same lock.
      if not Found_Grant and then C.Argument (1) /= "--parallel" and then Signed_Repair_Pending then
         Log ("deferring assessment while signed repairs are pending");
         return;
      end if;
      if not F.Exists (Queue & "grant") then Recover_Reservations; end if;
      --  Recover a half-published dispatch before a different project tries to use its queue.
      --  Clean still requires inode equality for each link before removal.
      if F.Exists (Queue & "grant") then
         declare
            Owner : constant String := Hash (Read (Queue & "grant"));
            Found : Boolean := False;
         begin
            for N in 1 .. 5 loop
               declare
                  File : constant String := Spool & "state-" & Trim (N'Image);
               begin
                  if F.Exists (File) and then Decode (Read (File)).Latest = Owner then
                     First := N;
                     Found := True;
                     exit;
                  end if;
               end;
            end loop;
            Need (Found, "foreign queue grant");
            if not F.Exists (Queue & "request.json") then
               Withdraw (First, Owner);
            end if;
         end;
      else
         Backlog := Current_Backlog;
      end if;
      for J in 0 .. 4 loop
         declare
            N : constant Positive := (First + J - 1) mod 5 + 1;
            Id : constant String := Trim (N'Image);
            Progress_Path : constant String := Spool & "state-" & Id;
            Item : Progress;
         begin
            --  The coordinator flock fences new signatures until handoff.
            --  An existing grant must be recovered before selecting new work.
            if (not Found_Grant or else J > 0) and then C.Argument (1) = "--parallel"
              and then Repair_Pending (Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR"), F.Simple_Name (Root (N)))
            then
               Waiting := True;
               Log ("project " & Id & " waiting for its signed repair");
               goto Next_Project;
            end if;
            if F.Exists (Progress_Path) then
               Item := Decode (Read (Progress_Path));
            else
               Item.Source := B (Setting ("baseline" & Id));
               Item.Coverage := B (Setting ("coverage" & Id));
            end if;
            if Found_Grant then
               --  Recovery precedes admission. The volatile backlog may be
               --  absent after reboot because preparation defers to the grant.
               Need (J = 0 and then Item.Original /= "", "missing assessment recovery state");
            end if;
            --  Never strand a signed handoff or a retry already in flight.
            if Item.Original = "" and then Item.Attempts = 0 and then (not Found_Grant or else J > 0)
              and then not Quality_Manager.Backlog.May_Inspect (Backlog, N)
            then
               Log ("Assessment discovery paused for project " & Id & " while earlier issues remain");
               Waiting := True;
               goto Next_Project;
            end if;
            Generation := 0;
            Failed := 0;
            if Item.Original /= "" then
               Need (Idle, "worker busy");
               Clean (Spool & T (Item.Latest));
               if J = 0 and then Found_Grant then Recover_Reservations; end if;
               Resolve (N, Item, Generation, Failed);
               Save (Progress_Path, Encode (Item));
               if Found_Grant then
                  Log ("assessment reconciled, refresh backlog before new dispatch");
                  return;
               end if;
            end if;
            declare
               Source : constant String := Ada_Quality.Checks.Source_Fingerprint (Root (N));
               Report : constant String := Root (N) & "/coverage/gcov-summary.txt";
               Coverage : String := Report_Hash (Report);
               Blocked : constant String := Spool & "incomplete-" & Id;
               Enrollment : U;
            begin
               Need (Quality_Manager.Production.Hex (Source, 16), "missing source");
               if Generation = 0 and then Item.Original = "" and then Item.Attempts = 0
                 and then Backlog.Required (N) /= Queue_Policy.Hold
               then
                  Enrollment := Enrollment_Event (N, Source);
               end if;
               if Generation = 0 and then Backlog.Required (N) /= Queue_Policy.Full then
                  if not Queue_Policy.Needs_Assessment (Backlog, N, Source)
                    and then (Enrollment = "" or else Item.Refresh_Event = Enrollment)
                  then
                     Log ("No registered refresh needed project " & Id & " evidence=" & Backlog.Required (N)'Image);
                     goto Next_Project;
                  end if;
                  Log ("Repair assessment due project " & Id & " without collecting coverage");
               elsif Generation = 0 and then Managed (N) and then Needs_Refresh (N, Report, Source) then
                  if C.Argument (1) in "--dispatch" | "--parallel" then
                     Waiting := True;
                     Log ("project " & Id & " waiting for independent coverage preparation");
                     goto Next_Project;
                  end if;
                  if Workspace_Busy then Log ("workspace busy before coverage, awaiting next scan"); return; end if;
                  --  A failed or interrupted collector must not monopolize the next timer tick.
                  Save (Path, Positive'Image (N mod 5 + 1));
                  Refresh (N, Source, Report, Coverage);
                  Coverage := Report_Hash (Report);
               end if;
               if Generation = 0 and then Item.Attempts > 0 and then F.Exists (Blocked)
                 and then Still_Blocked (N, Read (Blocked), Source, Coverage)
               then
                  Waiting := True;
                  Log ("project " & Id & " incomplete, waiting for changed source, coverage or dependency evidence");
               elsif Due (Item, Source, Coverage)
                 or else (Generation = 0 and then Backlog.Required (N) = Queue_Policy.Source_Only
                          and then Item.Backoff = 0)
                 or else (Enrollment /= "" and then Item.Refresh_Event /= Enrollment)
               then
                  if Workspace_Busy then Wait_For_Workspace; return; end if;
                  Check_Reconciliation (N, Item, Generation, Failed);
                  if Generation = 0 and then Item.Source /= Source then Item := (B (Source), others => <>); end if;
                  if Generation = 0 then Item.Coverage := B (Coverage); end if;
                  if Enrollment /= "" then Item.Refresh_Event := Enrollment; end if;
                  Need (Generation = 0 or else Failed > 0 or else Item.Source = Source, "stale planning resumption");
                  Save (Path, Positive'Image (N mod 5 + 1));
                  if C.Argument (1) = "--parallel" then
                     Save (Handoff & "exporting", Id);
                     if F.Exists (Turn_Path) then F.Delete_File (Turn_Path); end if;
                  end if;
                  begin
                     Submit (N, Progress_Path, Item, Generation, Failed,
                             Source_Only => Backlog.Required (N) = Queue_Policy.Source_Only);
                     if C.Argument (1) = "--dispatch" and then Item.Original /= "" then
                        Settle (N, Progress_Path, Item, Allow_Close => Failed = 0);
                     end if;
                  exception
                     when others =>
                        if C.Argument (1) = "--parallel" and then F.Exists (Handoff & "exporting") then
                           F.Delete_File (Handoff & "exporting");
                        end if;
                        raise;
                  end;
                  return;
               elsif Item.Backoff > 0 then
                  Waiting := True;
                  Log ("project " & Id & " waiting for retry at " & Image (Item.Retry_At));
               end if;
            end;
         exception
            when Worker_Draining => raise;
            when E : others =>
               Log ("project " & Id & " deferred: " & Ada.Exceptions.Exception_Message (E));
               Had_Error := True;
               exit when Found_Grant or else not Idle or else F.Exists (Queue & "grant");
         end;
         <<Next_Project>>
         null;
      end loop;
      Need (not Had_Error, "one or more projects deferred");
      if not Waiting then Log ("five projects current"); end if;
   end Tick;

   procedure Self_Test is
      Item : Progress := (B ("abcdabcdabcdabcd"), Coverage => B (Hash ("report")), others => <>);
      Grant : constant String := "grant" & ASCII.LF;
      Event : S.Stored_Entity;
      Probe : P.Execution_Result :=
        (Started => True, Exit_Status => 1,
         Error_Output => B ("Another Phase 12 run is active" & ASCII.LF), others => <>);
   begin
      Need (Unsubmitted (Hash (Grant), Hash (Grant), False)
            and then not Unsubmitted (Hash (Grant), Hash (Grant), True)
            and then not Unsubmitted (Hash (Grant), Hash ("foreign"), False)
            and then not Unsubmitted ("", "", False), "unsubmitted assessment ownership");
      declare
         Base : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-withdraw");
         Folder : constant String := Base & "/signed";
         Active : Boolean := True;
         procedure Set (Name, Value : String) is
         begin
            Profile.Set_Member (Profile.Root, Name, Profile.New_String (Value));
         end Set;
         procedure Detach is
         begin
            Need (F.Exists (Queue & "grant"), "grant lost before withdrawal");
            Clean (Folder, Detach_Intent);
         end Detach;
         function Quiet return Boolean is
         begin
            Need (not F.Exists (Queue & "intent.json"), "timer can reactivate assessment");
            return not Active;
         end Quiet;
         procedure Finish is
         begin
            Need (not Active, "premature grant cleanup");
            Clean (Folder, Finish_Withdrawal);
         end Finish;
         procedure Refuse is
         begin
            begin
               Detach;
            exception
               when Program_Error =>
                  Need (F.Exists (Queue & "intent.json") and then F.Exists (Queue & "grant"),
                        "partial withdrawal of foreign or submitted job");
                  return;
            end;
            raise Program_Error with "unsafe withdrawal accepted";
         end Refuse;
      begin
         Need (Base /= "", "no private withdrawal fixture");
         begin
            Profile.Set_Root (Profile.New_Object);
            Set ("home", Base);
            Set ("root4", Base);
            Set ("tools", Base);
            Set ("path", "/usr/bin");
            F.Create_Path (Queue);
            F.Create_Directory (Folder);
            Save (Folder & "/request.json", "request");
            Save (Folder & "/grant", Grant);
            Need (Hostkit.FS.Create_Hard_Link (Folder & "/request.json", Queue & "intent.json")
                  and then Hostkit.FS.Create_Hard_Link (Folder & "/grant", Queue & "grant")
                  and then Hostkit.FS.Create_Hard_Link (Folder & "/request.json", Queue & "request.json"),
                  "cannot stage signed queue fixture");
            Refuse;
            F.Delete_File (Queue & "request.json");
            Need (Hostkit.FS.Create_Link (Base & "/missing", Queue & "request.json"), "cannot stage link");
            Refuse;
            Need (Hostkit.FS.Delete_Link (Queue & "request.json"), "cannot remove test link");
            Save (Folder & "/grant.sig", "signature");
            Save (Queue & "grant.sig", "signature");
            Refuse;
            F.Delete_File (Queue & "grant.sig");
            Need (Hostkit.FS.Create_Hard_Link (Folder & "/grant.sig", Queue & "grant.sig"), "cannot link signature");
            begin
               Drain_Intent (Detach'Access, Quiet'Access, Finish'Access);
               Need (False, "active worker was ignored");
            exception
               when Worker_Draining =>
                  Need (F.Exists (Queue & "grant") and then F.Exists (Queue & "grant.sig")
                        and then not F.Exists (Queue & "intent.json"), "missing recovery fence");
            end;
            Active := False;
            Drain_Intent (Detach'Access, Quiet'Access, Finish'Access);
            Need (not F.Exists (Queue & "grant") and then not F.Exists (Queue & "grant.sig")
                  and then Read (Folder & "/grant") = Grant, "withdrawal did not resume");
         exception
            when others => F.Delete_Tree (Base); raise;
         end;
         F.Delete_Tree (Base);
      end;
      Need (Collector_Detail ("noise" & ASCII.LF & "coverage test failed: ./bin/tests test FAIL parser"
                              & ASCII.LF & "other") = "coverage test failed: ./bin/tests test FAIL parser",
            "collector test context");
      Need (Collector_Detail ("FAIL parser" & ASCII.ESC & "bad" & ASCII.CR & "other") = "FAIL parser bad"
            and then Collector_Detail ("unit.adb:2:1: error: bad input") = "unit.adb:2:1: error: bad input"
            and then Collector_Detail ("ERROR Secret=hidden") = "[sensitive diagnostic withheld]"
            and then Collector_Detail ("") = "no stderr received"
            and then Collector_Detail ("private output") = "no recognized diagnostic in stderr"
            and then Collector_Detail ("FAIL " & String'(1 .. 600 => 'a'))'Length = 492,
            "collector output bounds and redaction");
      declare
         Capacity, Execution, Integration, Global : S.Stored_Entity;
         Owner : constant String := Hash ("fixture owner");
      begin
         Frames.Put (Capacity.Payload, Owner);
         Frames.Put (Capacity.Payload, "200");
         declare
            Lease : S.Stored_Entity;
         begin
            Lease.Kind := S.Lease_Record;
            Lease.Generation := 1;
            Lease.Terminal := False;
            Lease.Entity_Key := B ("capacity:" & Owner);
            Frames.Put (Lease.Payload, Owner);
            Frames.Put (Lease.Payload, " 200");
            Need (Expired_Original (Lease, Owner, 201) and then not Expired_Original (Lease, Owner, 200)
                  and then not Expired_Original (Lease, Hash ("different"), 201), "reservation identity or expiry");
            Lease.Generation := 2;
            Need (not Expired_Original (Lease, Owner, 201), "replaced reservation");
            Lease.Generation := 1;
            Lease.Terminal := True;
            Need (not Expired_Original (Lease, Owner, 201), "already released reservation");
         end;
         Execution.State := B (Owner);
         Execution.Payload := B ("201");
         Integration := Execution;
         Global := Execution;
         Need (not Can_Yield (Capacity, Execution, Integration, Global, 100), "global lease still active");
         Global.Payload := B ("0");
         Need (Can_Yield (Capacity, Execution, Integration, Global, 100), "valid assessment reservation");
         Need (not Can_Yield (Capacity, Execution, Integration, Global, 200), "expired capacity");
         Integration.Payload := B ("100");
         Need (not Can_Yield (Capacity, Execution, Integration, Global, 100), "expired project lease");
         Integration := Execution;
         Execution.State := B (Hash ("another worker"));
         Need (not Can_Yield (Capacity, Execution, Integration, Global, 100), "owner mismatch");
      end;
      Need (Independent (5, 4) and then not Independent (4, 4) and then not Independent (1, 0)
            and then not Independent (3, 6), "project isolation");
      Need (Elapsed_Grant (1, 18_001, 18_001) and then not Elapsed_Grant (1, 18_001, 18_000)
            and then not Elapsed_Grant (1, 18_002, 19_000) and then not Elapsed_Grant (2, 1, 3), "grant expiry");
      Need (Interrupted ("timeout") and then Interrupted ("oom-kill") and then not Interrupted ("success")
            and then not Interrupted ("exit-code"), "unsafe automatic replay");
      declare
         Sample : constant String := "complete=true" & ASCII.LF & "inventory=gcov-production-lines-v3" & ASCII.LF
           & "source_fingerprint=src" & ASCII.LF & "toolchain_fingerprint=tool" & ASCII.LF
           & "covered=1" & ASCII.LF & "total=2" & ASCII.LF;
      begin
         declare
            Source : constant String := "abcdabcdabcdabcd";
            Prior : constant String := Source & Hash ("coverage");
            Marker : constant String := Prior & Hash ("pins");
         begin
            Need (Same_Inputs (Prior, Source, Hash ("coverage"), ""), "legacy marker lost");
            Need (Same_Inputs (Marker, Source, Hash ("coverage"), Hash ("pins")), "unchanged inputs retried");
            Need (not Same_Inputs (Marker, Source, Hash ("coverage"), Hash ("fixed")), "dependency fix missed");
            Need (not Same_Inputs (Marker, Source, Hash ("new"), Hash ("pins")), "new measurement missed");
            begin
               if Same_Inputs (Marker, Source, Hash ("coverage"), "") then raise Constraint_Error; end if;
               raise Constraint_Error;
            exception
               when Program_Error => null;
            end;
         end;
         Need (Current_Report (Sample, "src", "tool"), "valid below-policy report rejected");
         Need (not Current_Report (Sample, "old", "tool"), "stale report accepted");
         Need (not Current_Report (Sample, "src", "old"), "stale compiler accepted");
         Need (not Current_Report (Sample & "total=0", "src", "tool"), "duplicate count accepted");
         Need (not Current_Report ("", "src", "tool"), "absent report accepted");
      end;
      declare
         Pinned : constant D.Document := Parse ("{""coverage_refresh_sha"":""test""}");
         Empty : constant D.Document := Parse ("{}");
      begin
         for N in 1 .. 5 loop
            Need (Managed (N, Pinned) and then not Managed (N, Empty), "coverage project scope");
         end loop;
      end;
      Need (Recent_Turn (5, 604) and then not Recent_Turn (5, 605)
            and then not Recent_Turn (500, 300), "workspace turn expiry");
      Need (Lock_Busy (Probe), "launcher refusal missed");
      Probe.Timed_Out := True;
      Need (not Lock_Busy (Probe), "ambiguous timeout accepted for replay");
      Probe.Timed_Out := False;
      Probe.Standard_Output := B ("model output");
      Need (not Lock_Busy (Probe), "partial model output accepted for replay");
      Event.Kind := S.Event_Record;
      Event.Terminal := True;
      Event.State := B ("EXECUTING->INCONCLUSIVE");
      Event.Payload := B ("cause=assessment evidence is incomplete" & ASCII.LF & "evidence=");
      Need (Incomplete (Event), "incomplete assessment missed");
      Event.Terminal := False;
      Need (not Incomplete (Event), "unfinished event accepted");
      Event.Terminal := True;
      Event.Payload := B ("cause=unknown" & ASCII.LF & "evidence=");
      Need (not Incomplete (Event), "unrelated outcome accepted");
      Event.State := B ("EXECUTING->AWAITING_ASSESSMENT");
      Event.Payload := B ("cause=assessment completed" & ASCII.LF & "evidence=assessment: 42");
      Need (Measured (Event, 42) and then not Measured (Event, 43), "measurement identity");
      Event.State := B ("AWAITING_ASSESSMENT->INCONCLUSIVE");
      Event.Payload := B ("cause=" & Stale_Cause & ASCII.LF & "evidence=1234567890abcdef");
      Need (Stale_Result (Event, "1234567890abcdef") and then not Stale_Result (Event, "1234567890abcdee"),
            "stale measurement source");
      Event.Terminal := False;
      Need (not Stale_Result (Event, "1234567890abcdef"), "unfinished stale receipt");
      Event.Terminal := True;
      Event.State := B ("EXECUTING->NEEDS_INTERVENTION");
      Need (not Lost_Heartbeat (Event), "unrelated intervention accepted");
      Event.Generation := 1;
      Event.Payload := B ("cause=signed assessment plan changed" & ASCII.LF & "evidence=");
      Need (Plan_Refusal (Event), "initial plan refusal missed");
      Event.Terminal := False;
      Need (not Plan_Refusal (Event), "unfinished refusal accepted");
      Event.Terminal := True;
      Append (Event.Payload, "assessment:1");
      Need (not Plan_Refusal (Event), "refusal with producer evidence accepted");
      Event.State := B ("QUEUED->EXECUTING");
      Event.Payload := B ("cause=original assessment request resumed" & ASCII.LF & "evidence=");
      Need (not Initial_Dispatch (Event), "resumed operation mistaken for fresh dispatch");
      Event.Payload := B ("cause=authoritative assessment dispatched" & ASCII.LF & "evidence=");
      Need (Initial_Dispatch (Event), "initial dispatch missed");
      Event.State := B ("EXECUTING->NEEDS_INTERVENTION");
      Event.Payload := B ("cause=open database: database file is locked by another process" & ASCII.LF & "evidence=");
      Need (Refused_Open (Event) and then not Lost_Heartbeat (Event), "database lock not recognized");
      Append (Event.Payload, "assessment:1");
      Need (not Refused_Open (Event), "lock with producer evidence accepted");
      Event.Payload := B ("cause=assessment heartbeat lost ownership" & ASCII.LF & "evidence=");
      Need (not Refused_Open (Event), "heartbeat mistaken for lock");
      Need (Lost_Heartbeat (Event), "expired heartbeat missed");
      Event.Terminal := False;
      Need (not Lost_Heartbeat (Event), "unfinished heartbeat event accepted");
      Event.Terminal := True;
      Event.State := B ("QUEUED->VERIFIED");
      Event.Payload := B ("cause=maintenance coordination pass completed" & ASCII.LF & "evidence=work:x:FAILED");
      Need (Completed (Event, "x", "FAILED"), "completion evidence missed");
      Need (not Completed (Event, "y", "FAILED") and then not Completed (Event, "x", "VERIFIED"),
            "substituted completion accepted");
      Event.Terminal := False;
      Need (not Completed (Event, "x", "FAILED"), "nonterminal completion accepted");
      Need (not Due (Item, T (Item.Source), Hash ("report")), "duplicate");
      Need (Due (Item, "1234567890abcdef", Hash ("report")), "change missed");
      declare
         Test : Progress := Item;
      begin
         for Step in 1 .. 7 loop
            Test.Attempts := Test.Attempts + 1;
            Defer_Admission (Test, 100);
            Test := Decode (Encode (Test));
            Need (Test.Attempts = 0 and then Test.Retry_At in 400 .. 3_700
                  and then not Due (Test, T (Test.Source), Hash ("report"), Test.Retry_At - 1)
                  and then Due (Test, T (Test.Source), Hash ("report"), Test.Retry_At), "admission delay");
         end loop;
         Test.Attempts := 3;
         Defer_Admission (Test, 200);
         Need (Test.Attempts = 2 and then Test.Retry_At = 3_800, "lost previous producer failures");
      end;
      Need (Grant_Line (Grant & ASCII.LF) = Grant and then Grant_Line (Grant) = Grant, "grant framing");
      Need (Grant_Line (Grant & "x") /= Grant, "grant suffix accepted");
      Need (Due (Item, T (Item.Source), Hash ("fresh")), "new coverage missed");
      for N in 1 .. 12 loop
         Item.Attempts := N;
         Item := Decode (Encode (Item));
         Need (Due (Item, T (Item.Source), Hash ("report")), "retry blocked by count");
      end loop;
      Need (Increment (Natural'Last) = Natural'Last, "counter overflow");
      declare
         Test : Progress := Item;
      begin
         Test.Refresh_Event := B (Hash ("enrolled"));
         Need (Decode (Encode (Test)) = Test, "lost enrollment event on restart");
         Schedule_Retry (Test, 100);
         Need (Decode (Encode (Test)) = Test, "lost enrollment event during backoff");
      end;
      declare
         Holder : constant String := Hash ("owner");
         Proof : constant String := Hash ("proof");
         Lease, Journal, Aborted, Event : S.Stored_Entity;
      begin
         Lease.Kind := S.Lease_Record;
         Lease.State := B (Holder);
         Lease.Payload := B (" 200");
         Lease.Generation := 1;
         Need (Same_Reservation (Lease, Holder, " 200")
               and then not Same_Reservation (Lease, Hash ("other"), " 200")
               and then not Same_Reservation (Lease, Holder, " 201"), "preflight reservation mismatch");
         Lease.Payload := B (" 0");
         Need (Same_Reservation (Lease, Holder, " 200"), "interrupted preflight cleanup");
         Lease.Generation := 2;
         Need (not Same_Reservation (Lease, Holder, " 200"), "replacement preflight reservation");
         Journal := (1, S.Journal_Record, B ("journal"), B ("ABORTED"), B ("receipt"), True, 3);
         Aborted := (2, S.Event_Record, B ("abort"), B ("EXECUTING->QUEUED"),
                     B ("cause=native preflight failed before invocation" & ASCII.LF & "evidence=" & Proof), True, 1);
         Event := (3, S.Event_Record, B ("retire"), B ("QUEUED->SUPERSEDED"),
                   B ("cause=reassess after native model enrollment" & ASCII.LF & "evidence=" & Proof), True, 1);
         Need (Preflight_Closed (Journal, Aborted, Event, Proof, "receipt")
               and then not Preflight_Closed (Journal, Aborted, Event, Proof, "changed")
               and then not Preflight_Closed (Journal, Aborted, Event, Holder, "receipt"), "preflight proof mismatch");
         Journal.Terminal := False;
         Need (not Preflight_Closed (Journal, Aborted, Event, Proof, "receipt"), "open preflight journal");
      end;
      Need (Recent (95, 100) and then not Recent (94, 100) and then not Recent (101, 100)
            and then not Recent (0, 1), "capacity observation selection");
      Item.Original := B (Hash ("original"));
      Item.Latest := B (Hash ("reconciliation"));
      for N in 1 .. 12 loop
         Item.Resumptions := N;
         Schedule_Retry (Item, 100);
         Item := Decode (Encode (Item));
         Need (not Due (Item, "changed", Hash ("new"), Item.Retry_At - 1)
               and then Due (Item, T (Item.Source), Hash ("report"), Item.Retry_At), "resumption delay");
      end loop;
      begin
         Item.Latest := Item.Original;
         Item := Decode (Encode (Item));
         raise Constraint_Error;
      exception
         when Program_Error => Item.Latest := B (Hash ("reconciliation"));
      end;
      begin
         Item := Decode (Encode (Item) & "x");
         raise Constraint_Error;
      exception
         when Program_Error => null;
      end;
      declare
         function Decision (Code, Token, Lease : String) return D.Document is
           (Parse ("{""schema_version"":1,""command"":""resources show"",""job"":""request"",""decided_at"":104,"
                   & """decision"":""" & Code & """,""decision_fence"":" & Token & ",""reservation"":" & Lease & "}"));
         Denied : constant D.Document := Decision ("STALE_EVIDENCE", "0", "null");
      begin
         Need (Refused (Denied, "request", 100, 105)
               and then Refused (Decision ("RESOURCE_LIMIT", "0", "null"), "request", 100, 105)
               and then not Refused (Denied, "other", 100, 105)
               and then not Refused (Denied, "request", 100, 104)
               and then not Refused (Denied, "request", 105, 110)
               and then not Refused (Decision ("SUCCESS", "1", "{}"), "request", 100, 105)
               and then not Refused (Decision ("NOT_READY", "0", "{}"), "request", 100, 105)
               and then not Refused (Decision ("RESOURCE_LIMIT", "1", "null"), "request", 100, 105),
               "unsafe planning refusal");
      end;
      Need (Valid_Window (100, 700, 101, False) and then Valid_Window (100, 400, 401, True)
            and then Valid_Window (100, 700, 700, True) and then not Valid_Window (100, 400, 101, False)
            and then not Valid_Window (100, 700, 699, True) and then not Valid_Window (100, 701, 101, False)
            and then not Valid_Window (100, 700, 585, False) and then not Valid_Window (101, 701, 100, False)
            and then Sample_Delay (100, 257, 700) = 157, "invalid assessment authorization window");
      Need (Fresh_For_Handoff (93, 100) and then not Fresh_For_Handoff (92, 100)
            and then not Fresh_For_Handoff (101, 100) and then not Fresh_For_Handoff (0, 1),
            "expired or future observation accepted");
      --  A progress pulse four seconds after a 227-second inspection
      --  must not cause premature collection of a ten-second sample.
      declare
         Listen_At : constant Seconds := 327 + Sample_Delay (100, 327, 700);
      begin
         Need (Listen_At = 554 and then Inspection_Wait (331, Listen_At) = 5
               and then Inspection_Wait (553, Listen_At) = 1 and then Inspection_Wait (554, Listen_At) = 0
               and then Inspection_Wait (555, Listen_At) = 0, "early inspection pulse");
      end;
      Need (Can_Await_Start (100, 341, 700) and then Can_Await_Start (100, 669, 700)
            and then not Can_Await_Start (100, 670, 700) and then not Can_Await_Start (100, 701, 700)
            and then not Can_Await_Start (100, 99, 700), "assessment heartbeat deadline");
      Need (Sample_Delay (100, 110, 400) = 10 and then Sample_Delay (100, 192, 400) = 92
            and then Sample_Delay (100, 236, 400) = 134
            and then Sample_Delay (100, 300, 400) = 70 and then Sample_Delay (100, 370, 400) = 0
            and then Sample_Delay (100, 99, 400) = 0 and then Sample_Delay (100, 401, 400) = 0,
            "observation timing must stay inside the signed window");
      declare
         Pins : constant D.Document := Parse ("{""revision5"":3,""revision1"":0}");
      begin
         Need (Approved_Revision (Pins, "5") = 3 and then Approved_Revision (Pins, "4") = 2,
               "revision pins must be project specific");
         begin
            if Approved_Revision (Pins, "1") = 0 then raise Constraint_Error; end if;
            raise Constraint_Error;
         exception
            when Program_Error => null;
         end;
      end;
      declare
         Sizes : Project_Sizes := [16_570, 0, 10_257, 156_341, 24_083];
         Served : Served_Set := [others => '0'];
         Order : constant Project_Sizes := [3, 1, 5, 4, 3];
         Choice : Natural;
      begin
         for Expected of Order loop
            Choose_Project (Sizes, 4, Served, Choice);
            Need (Choice = Expected, "small-first coverage rotation");
         end loop;
         Sizes := [others => 0];
         Choose_Project (Sizes, 4, Served, Choice);
         Need (Choice = 0, "idle coverage rotation");
         Sizes := [others => 1];
         Choose_Project (Sizes, 4, Served, Choice);
         Need (Choice = 4, "coverage tie did not honor cursor");
         Need (Estimate_Size ("covered=1" & ASCII.LF & "total=23" & ASCII.LF) = 23
               and then Estimate_Size ("unknown") = 1, "coverage inventory estimate");
      end;
      Need (Reconciliation_Due (1, 41, 100, 100)
            and then not Reconciliation_Due (0, 41, 100, 100)
            and then not Reconciliation_Due (1, 0, 100, 100)
            and then not Reconciliation_Due (1, 41, 101, 100), "failure confirmation eligibility");
      Log ("automatic assessment state tests passed");
   end Self_Test;
begin
   C.Set_Exit_Status (C.Failure);
   if C.Argument_Count = 1 and then C.Argument (1) = "--self-test" then
      Self_Test;
   else
      Need ((C.Argument_Count = 3 and then
               C.Argument (1) in "--check" | "--run" | "--refresh" | "--prepare"
                 | "--dispatch" | "--parallel" | "--drain" | "--settle")
            or else (C.Argument_Count = 4 and then C.Argument (1) in "--recover" | "--inspect-stale"),
            "invalid driver arguments");
      declare
         Bytes : constant String := Read (C.Argument (2));
      begin
         Need (Hash (Bytes) = C.Argument (3), "profile pin mismatch");
         Load (Bytes, Profile);
      end;
      if C.Argument (1) = "--recover" then
         Recover_Unit (C.Argument (4));
         C.Set_Exit_Status (C.Success);
         return;
      end if;
      Validate;
      if C.Argument (1) = "--inspect-stale" then
         declare
            N : constant Positive range 1 .. 5 := Positive'Value (C.Argument (4));
            Item : Progress := Decode (Read (Spool & "state-" & Trim (N'Image)));
            Generation : Seconds;
            Failed : Natural;
         begin
            Need (Hex (T (Item.Original)), "no original assessment");
            Resolve (N, Item, Generation, Failed, Inspect_Only => True);
         end;
      elsif C.Argument (1) = "--settle" then
         Settle_Pending;
      elsif C.Argument (1) = "--drain" then
         Drain;
      elsif C.Argument (1) = "--prepare" then
         Prepare;
      elsif C.Argument (1) = "--check" then
         Log ("workspace busy " & Workspace_Busy'Image);
         for N in 1 .. 5 loop
            declare
               Path : constant String := Spool & "state-" & Trim (N'Image);
               Source : constant String := Ada_Quality.Checks.Source_Fingerprint (Root (N));
            begin
               Log ("project" & N'Image & " " & Source);
               if Queue_Policy.Enabled then
                  declare
                     Snapshot : constant Queue_Policy.Snapshot := Current_Backlog;
                  begin
                     Log ("evidence=" & Snapshot.Required (N)'Image & " assessment permitted="
                          & Queue_Policy.Needs_Assessment (Snapshot, N, Source)'Image);
                  end;
               end if;
               if Managed (N) then
                  declare
                     Prior : constant Inc.Incident := Events.Load (Incident_Dir, Parent_Key (N));
                  begin
                     if Prior.Occurrences > 0 then
                        Log ("last preparation incident " & Hash (Inc.Encode (Prior)) & " " & Prior.Reason'Image
                             & " count" & Prior.Occurrences'Image & " since " & Image (Prior.First)
                             & " fresh report " & Events.Reported
                               (Incident_Dir, Prior, Input_Key (N, Source),
                                Report_Hash (Root (N) & "/coverage/gcov-summary.txt"))'Image);
                        Log ("verified preparation successor " & Events.Progressed
                               (Incident_Dir, Prior, Input_Key (N, Source),
                                Report_Hash (Root (N) & "/coverage/gcov-summary.txt"))'Image);
                     end if;
                  end;
                  Log ("coverage refresh due "
                       & Boolean'Image (Current_Backlog.Required (N) = Queue_Policy.Full and then
                          Needs_Refresh (N, Root (N) & "/coverage/gcov-summary.txt", Source)));
               end if;
               if F.Exists (Path) then
                  declare
                     Item : constant Progress := Decode (Read (Path));
                  begin
                     Log ("attempts" & Item.Attempts'Image & " resumptions" & Item.Resumptions'Image &
                          " retry_at " & Image (Item.Retry_At) & " due " &
                          Due (Item, Source, Report_Hash (Root (N) & "/coverage/gcov-summary.txt"))'Image);
                  end;
               end if;
            end;
         end loop;
      elsif C.Argument (1) = "--refresh" then
         Need (Managed (3), "coverage collector is not configured");
         for N in 1 .. 5 loop
            if Managed (N) then
               declare
                  Source : constant String := Ada_Quality.Checks.Source_Fingerprint (Root (N));
                  Path : constant String := Root (N) & "/coverage/gcov-summary.txt";
               begin
                  Need (Quality_Manager.Production.Hex (Source, 16), "missing source");
                  if Needs_Refresh (N, Path, Source) then
                     Refresh (N, Source, Path, Report_Hash (Path));
                  end if;
               end;
            end if;
         end loop;
      else
         Tick;
      end if;
   end if;
   C.Set_Exit_Status (C.Success);
exception
   when Worker_Draining =>
      --  Keep failure status so systemd skips ExecStartPost database capture.
      Log ("assessment worker draining, deferring capture and reconciliation to the next cycle");
   when E : others =>
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information (E));
end QM_Automatic_Assessment;
