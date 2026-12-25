with Ada.Command_Line;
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
   use type O.Outcome, I.Cause, I.Seconds;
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
      if Starts (Msg, "incident ") and then Start = Msg'First + 73
        and then Last = Start + 10 and then Msg'Last >= Last + 24
        and then Msg (Last - 1) in '1' .. '5'
        and then (for all C of Msg (Last + 8 .. Last + 23) => C in '0' .. '9' | 'a' .. 'f')
      then
         return Msg (Start .. Last + 23);
      end if;
      return "";
   end Subject;

   function Classify (Msg : String) return I.Cause is
      function Has (Part : String) return Boolean is (Ada.Strings.Fixed.Index (Msg, Part) > 0);
   begin
      if Subject (Msg) /= "" then
         for Kind in I.Cause loop
            if Has (" " & Kind'Image & " occurrences ") then return Kind; end if;
         end loop;
      end if;
      if Has ("entity key already has different content") or else Has ("scope-drift") then return I.Storage_Conflict;
      elsif Msg in "Blocked: health evidence too old" | "Blocked: supervision expired before dispatch"
        | "Blocked: grant expired during supervised observation" then return I.Measurement_Failure;
      elsif Msg = "Blocked: health refused dispatch" then return I.Health_Refusal;
      elsif Msg = "Blocked: pending notifications" then return I.Pending_Notifications;
      elsif Msg = "Blocked: cannot publish repair checkpoint" then return I.Process_Failure;
      elsif Has ("missing model peak RSS") or else Has ("MISSING_MEASUREMENT") or else Has ("INVALID_MEASUREMENT")
      then return I.Measurement_Failure;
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

   function Progress (Msg : String) return Boolean is
     (Starts (Msg, "verified ") or else Starts (Msg, "refreshed coverage for project ")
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
      Add ("--user-unit=quality-manager-integration.service");
      Add ("--user-unit=quality-manager-monitor.service");
      Add ("--user-unit=improve-coverage-*.service");
      Add ("--grep=^(incident [0-9a-f]{64} project |"
           & "Blocked:|FAIL |raised |waiting for |Waiting for |workspace busy|deferring assessment"
           & "|project [0-9]+ waiting for|verified |refreshed coverage for project |Independent qualification retained"
           & "|Integrated |coordinator health unverified)");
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
            elsif Reason = I.Storage_Conflict then I.Publication
            elsif Unit = "quality-manager-monitor.service" then I.Verification
            else I.Execution);
      begin
         if not Starts (Unit, "quality-manager-") and then not Starts (Unit, "improve-coverage-") then
            raise I.Invalid;
         end if;
         if Progress (Message) then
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
   end Poll;
begin
   C.Set_Exit_Status (C.Failure);
   if C.Argument_Count = 1 and then C.Argument (1) = "--self-test" then
      if Classify ("incident " & String'(1 .. 64 => 'a') & " project 1 source 72b6616b61816c29"
                   & " PREREQUISITE_TEST occurrences 2") /= I.Prerequisite_Test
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
