with Ada.Calendar.Conversions;
with Ada.Command_Line;
with Quality_Manager.Production;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Incidents.Journal;
with Quality_Manager.Integrations.Observations;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Release_Policy;

--  No access to a signing key or coordinator DB is needed to notice a stall.
procedure QM_Recovery_Watch is
   package C renames Ada.Command_Line;
   package D renames Jsonlib.Documents;
   package I renames Quality_Manager.Incidents;
   package J renames I.Journal;
   package P renames Quality_Manager.Integrations.Processes;
   package O renames Quality_Manager.Integrations.Observations;
   use type O.Outcome, I.Cause, I.Seconds, I.Routing;
   function B (S : String) return Unbounded_String renames To_Unbounded_String;
   function T (S : Unbounded_String) return String renames To_String;
   function Hash (S : String) return String renames I.Identity;
   function Read (Path : String) return String renames Quality_Manager.Release_Policy.Read_Regular_File;
   procedure Log (Msg : String) renames Ada.Text_IO.Put_Line;
   function Starts (Msg, Prefix : String) return Boolean is
     (Msg'Length >= Prefix'Length and then Msg (Msg'First .. Msg'First + Prefix'Length - 1) = Prefix);

   function Subject (Msg : String) return String is
      Start : constant Natural := Ada.Strings.Fixed.Index (Msg, " project ");
      Last : constant Natural := Ada.Strings.Fixed.Index (Msg, " source ");
   begin
      if Msg in "Blocked: defer for available memory" | "Waiting for available memory before repair planning" then
         return " memory";
      elsif Msg = "Blocked: defer for outstanding reservations" then return " reservations";
      elsif Msg = "Blocked: defer for workspace disk space" then return " disk";
      elsif Starts (Msg, "project ") and then Msg'Length > 10 and then Msg (Msg'First + 8) in '1' .. '5'
        and then Starts (Msg (Msg'First + 9 .. Msg'Last), " waiting for ")
      then
         return " project " & Msg (Msg'First + 8);
      end if;
      if Starts (Msg, "incident ") and then Start = Msg'First + 73
        and then Last = Start + 10 and then Msg'Last >= Last + 24
        and then Msg (Last - 1) in '1' .. '5'
        and then (for all C of Msg (Last + 8 .. Last + 23) => C in '0' .. '9' | 'a' .. 'f')
      then
         return Msg (Start .. Last + 23);
      end if;
      return "";
   end Subject;

   function Measurement_Error (Msg : String) return Boolean is
     (Starts (Msg, "measurement incomplete") or else Starts (Msg, "candidate request changed on replay")
      or else Starts (Msg, "Candidate measurement failed "));

   function Classify (Msg : String) return I.Cause is
      function Has (Part : String) return Boolean is (Ada.Strings.Fixed.Index (Msg, Part) > 0);
   begin
      if Subject (Msg) /= "" then
         for Kind in I.Cause loop
            if Has (" " & Kind'Image & " occurrences ") then return Kind; end if;
         end loop;
      end if;
      if Measurement_Error (Msg) then return I.Measurement_Failure;
      elsif Has ("entity key already has different content") or else Has ("scope-drift") then return I.Storage_Conflict;
      elsif Msg in "Blocked: health evidence too old" | "Blocked: supervision expired before dispatch"
        | "Blocked: grant expired during supervised observation" then return I.Measurement_Failure;
      elsif Msg = "Blocked: health refused dispatch" then return I.Health_Refusal;
      elsif Msg = "Blocked: pending notifications" then return I.Pending_Notifications;
      elsif Msg = "Blocked: cannot publish repair checkpoint" then return I.Process_Failure;
      elsif Has ("missing model peak RSS") or else Has ("MISSING_MEASUREMENT") or else Has ("INVALID_MEASUREMENT")
      then return I.Measurement_Failure;
      elsif Msg in "Blocked: defer for available memory" | "Blocked: defer for outstanding reservations"
        | "Blocked: defer for workspace disk space" | "Waiting for available memory before repair planning"
        | "coverage deferred for pending assessment export or repair probe"
        or else Has ("waiting for its signed repair") then return I.Resource_Wait;
      elsif Has ("workspace busy") or else Has ("WORKSPACE_BUSY") or else Has ("signed repairs are pending")
      then return I.Resource_Wait;
      elsif Has ("current source assessment") or else Has ("current assessment") or else Has ("waiting for independent")
      then return I.Missing_Assessment;
      elsif Starts (Msg, "FAIL ") or else Has ("complexity contract") then return I.Prerequisite_Test;
      elsif Has ("COMMAND_FAILED") or else Has ("TIMED_OUT") or else Has ("command failed")
        or else Has ("coordinator health unverified") then return I.Process_Failure;
      else return I.Unknown;
      end if;
   end Classify;

   function Verified (Msg : String) return Boolean is
     (Starts (Msg, "verified ") and then Msg'Length = 73
      and then Quality_Manager.Production.Hex (Msg (Msg'First + 9 .. Msg'Last)));

   function Progress (Msg : String) return Boolean is
     (Verified (Msg) or else Starts (Msg, "refreshed coverage for project ")
      or else Starts (Msg, "Independent qualification retained") or else Starts (Msg, "Integrated "));

   function Query (Cursor : String) return String is
      Cmd : P.Request;
      Answer : P.Execution_Result;
      procedure Add (Value : String) is
      begin
         Cmd.Arguments.Append (B (Value));
      end Add;
   begin
      Cmd.Working_Directory := B ("/");
      Cmd.Executable := B ("/usr/bin/journalctl");
      Cmd.Environment.Append (B ("LANG=C.UTF-8"));
      Cmd.Environment.Append (B ("HOME=" & Ada.Environment_Variables.Value ("HOME")));
      Cmd.Environment.Append (B ("XDG_RUNTIME_DIR=" & Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR")));
      Add ("--user");
      Add ("--no-pager");
      Add ("--output=json");
      Add ("--output-fields=MESSAGE,_SYSTEMD_USER_UNIT,_SYSTEMD_INVOCATION_ID");
      Add ("--user-unit=quality-manager-automatic.service");
      Add ("--user-unit=quality-manager-prepare.service");
      Add ("--user-unit=quality-manager-low-risk-*.service");
      Add ("--user-unit=quality-manager-audit-*.service");
      Add ("--user-unit=quality-manager-audit-measure.service");
      Add ("--user-unit=quality-manager-integration.service");
      Add ("--user-unit=quality-manager-monitor.service");
      Add ("--user-unit=improve-coverage-*.service");
      Add ("--grep=^(incident [0-9a-f]{64} project |"
           & "measurement incomplete|candidate request changed on replay|Candidate measurement failed |"
           & "Blocked:|FAIL |raised |waiting for |Waiting for |workspace busy|deferring assessment"
           & "|project [0-9]+ waiting for|verified |refreshed coverage for project |Independent qualification retained"
           & "|coverage deferred for pending assessment|Integrated |coordinator health unverified)");
      if Cursor = "" then
         Add ("--since=-1hour");
      else
         Add ("--after-cursor=" & Cursor);
      end if;
      P.Execute (Cmd, Answer);
      if Answer.Started and then Answer.Exit_Status = 1 and then Length (Answer.Error_Output) = 0
        and then Length (Answer.Standard_Output) = 0 and then not Answer.Timed_Out
        and then not Answer.Cancelled and then not Answer.Output_Exceeded
      then return ""; end if;
      if O.Inspect (Answer, False).Kind /= O.Completed then
         raise Program_Error with O.Diagnostic (Answer, O.Inspect (Answer, False));
      end if;
      return T (Answer.Standard_Output);
   end Query;

   procedure Consume (Directory, Bytes : String) is
      Doc : D.Document;
      Error : Jsonlib.Errors.Error_Info;
      function Field (Name : String) return String is (Doc.As_String (Doc.Member (Doc.Root, Name)));
   begin
      Jsonlib.Parsers.Parse (Bytes, Doc, Error,
        (Max_Depth => 4, Max_Length => 65_536, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      if Jsonlib.Errors.Failed (Error) then raise I.Invalid; end if;
      declare
         Unit : constant String := Field ("_SYSTEMD_USER_UNIT");
         Message : constant String := Field ("MESSAGE");
         Cursor : constant String := Field ("__CURSOR");
         At_Time : constant I.Seconds := I.Seconds'Value (Field ("__REALTIME_TIMESTAMP")) / 1_000_000;
         Reason : constant I.Cause := Classify (Message);
         Key : constant String := Hash ("observer-v1/" & Unit & Subject (Message) & "/" & Reason'Image);
         Step : constant I.Stage :=
           (if Unit = "quality-manager-prepare.service" then I.Preparation
            elsif Unit = "quality-manager-automatic.service" then I.Assessment
            elsif Measurement_Error (Message) then I.Assessment
            elsif Reason = I.Storage_Conflict then I.Publication
            elsif Unit = "quality-manager-monitor.service" then I.Verification
            else I.Execution);
      begin
         if not Starts (Unit, "quality-manager-") and then not Starts (Unit, "improve-coverage-") then
            raise I.Invalid;
         end if;
         if Message = "Waiting for exact audit publication approval" then
            --  No matching work was selected. Already published tasks also take this path.
            null;
         elsif Verified (Message) and then Unit = "quality-manager-automatic.service" then
            J.Observe_Verification (Directory, Message (Message'First + 9 .. Message'Last), At_Time);
            Log ("verified assessment observed at" & At_Time'Image);
         elsif Starts (Message, "verified preparation successor project") then
            Log ("linked assessment evidence=" & Hash (Message));
         elsif Progress (Message) then
            Log ("progress " & Unit & " at" & At_Time'Image & " evidence=" & Hash (Message));
         else
            declare
               Prior : constant I.Incident := J.Load (Directory, Key);
               Evidence : constant String := Hash (Hash (Cursor) & Hash (Message));
            begin
               if Prior.Evidence /= Evidence then
                  declare
                     Event : constant I.Incident :=
                       I.Observe (Prior, Key, Hash (Unit), Evidence, Step, Reason, At_Time);
                  begin
                     J.Append (Directory, Event);
                     Log ("incident " & Unit & Subject (Message) & " " & Reason'Image
                          & " occurrences" & Event.Occurrences'Image
                          & " since" & Event.First'Image & " next=" & I.Next_Action (Event)'Image);
                  end;
               end if;
            end;
         end if;
         J.Checkpoint (Directory, Cursor);
      end;
   end Consume;

   procedure Poll (Directory : String) is
      Path : constant String := Directory & "/observer.cursor";
      Data : constant String := Query (if Ada.Directories.Exists (Path) then Read (Path) else "");
      First : Positive := Data'First;
      Last : Natural;
   begin
      while First <= Data'Last loop
         Last := Ada.Strings.Fixed.Index (Data, "" & ASCII.LF, First);
         if Last = 0 then raise I.Invalid; end if;
         Consume (Directory, Data (First .. Last - 1));
         First := Last + 1;
      end loop;
      declare
         Last_Verified : constant I.Seconds := J.Last_Verification (Directory);
         Now : constant I.Seconds := I.Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
      begin
         if Last_Verified = 0 or else Now < Last_Verified then
            Log ("verified assessment age unavailable");
         else
            Log ("seconds since last verified assessment" & I.Seconds'Image (Now - Last_Verified));
         end if;
      end;
   end Poll;
begin
   C.Set_Exit_Status (C.Failure);
   if C.Argument_Count = 1 and then C.Argument (1) = "--self-test" then
      if Classify ("Blocked: defer for available memory") /= I.Resource_Wait
        or else Classify ("Waiting for available memory before repair planning") /= I.Resource_Wait
        or else Subject ("Blocked: defer for available memory") =
          Subject ("Blocked: defer for outstanding reservations")
        or else Subject ("project 1 waiting for coverage") = Subject ("project 3 waiting for coverage")
        or else Verified ("verified preparation successor FALSE") or else not Verified ("verified " & Hash ("job"))
        or else Classify ("incident " & String'(1 .. 64 => 'a') & " project 1 source 72b6616b61816c29"
                   & " PREREQUISITE_TEST occurrences 2") /= I.Prerequisite_Test
        or else Classify ("measurement incomplete") /= I.Measurement_Failure
        or else Classify ("candidate request changed on replay") /= I.Measurement_Failure
        or else I.Next_Action ((Reason => Classify ("Candidate measurement failed run=100"), others => <>))
          /= I.Remeasure
        or else Classify ("Blocked: health evidence too old") /= I.Measurement_Failure
        or else Classify ("Blocked: pending notifications") /= I.Pending_Notifications
        or else Classify ("Blocked: health refused dispatch") /= I.Health_Refusal
        or else Classify ("Blocked: unknown health failure") /= I.Unknown
        or else Classify ("Blocked: missing model peak RSS") /= I.Measurement_Failure
        or else Classify ("Blocked: entity key already has different content") /= I.Storage_Conflict
        or else Classify ("waiting for current source assessment") /= I.Missing_Assessment
        or else Progress ("idle, previous invocation succeeded, timer waiting")
        or else Progress ("scheduled reconciliation for an expired delegation")
        or else not Progress ("refreshed coverage for project 1")
      then raise Program_Error; end if;
      Log ("observer checks passed");
   elsif C.Argument_Count = 1 then
      Poll (C.Argument (1));
   else
      raise Program_Error with "expected private incident directory";
   end if;
   C.Set_Exit_Status (C.Success);
exception
   when E : others => Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information (E));
end QM_Recovery_Watch;
