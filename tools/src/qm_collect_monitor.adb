with Ada.Calendar.Conversions;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Production;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Results;

--  Collect the previous complete UTC day without inferring the operating schedule.
procedure QM_Collect_Monitor is
   package D renames Jsonlib.Documents;
   package P renames Quality_Manager.Integrations.Processes;
   package R renames Quality_Manager.Results;
   package A renames Quality_Manager.Release_Artifacts;
   package Q renames Quality_Manager.Production;
   use type R.Result_Kind;
   use type D.Value_Kind;
   subtype Seconds is Long_Long_Integer;
   function Image (N : Seconds) return String is (Ada.Strings.Fixed.Trim (N'Image, Ada.Strings.Both));
   function U (S : String) return Unbounded_String renames To_Unbounded_String;
   Hourly : constant Boolean := Argument_Count = 3 and then Argument (3) = "--last-hour";
   Now : constant Seconds := Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
   Hours : constant Seconds := (if Hourly then 1 else 24);
   Window : constant Seconds := Hours * 3_600;
   Start : constant Seconds := (Now / Window - 1) * Window;
   Day : constant Seconds := Start / 86_400;
   Slots : String (1 .. Positive (Hours * 60)) := [others => '?'];
   Records : Unbounded_String;
   Samples : Natural := 0;
   Invalid : exception;
   procedure Require (Ok : Boolean) is
   begin
      if not Ok then raise Invalid; end if;
   end Require;

   procedure Observe (Line : String; Hour : Seconds) is
      Doc : D.Document;
      Error : Jsonlib.Errors.Error_Info;
      function Field (Name : String) return String is
      begin
         if not Doc.Has_Member (Doc.Root, Name) or else Doc.Kind (Doc.Member (Doc.Root, Name)) /= D.String_Value then
            return "";
         end if;
         return Doc.As_String (Doc.Member (Doc.Root, Name));
      end Field;
   begin
      Jsonlib.Parsers.Parse
        (Line, Doc, Error, (Max_Depth => 8, Max_Length => 16_384, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error) and then Doc.Kind (Doc.Root) = D.Object_Value);
      declare
         Stamp : constant Seconds := Seconds'Value (Field ("__REALTIME_TIMESTAMP"));
         Time : constant Seconds := Stamp / 1_000_000;
         Msg : constant String := Field ("MESSAGE");
         Invocation : constant String := Field ("_SYSTEMD_INVOCATION_ID");
         Slot : Positive;
         State : Character := 'F';
      begin
         Require (Time >= Hour and then Time < Hour + 3_600);
         Slot := Positive ((Time - Start) / 60 + 1);
         if Field ("_UID") = Argument (1) and then Field ("_TRANSPORT") = "stdout"
           and then Field ("_SYSTEMD_USER_UNIT") = "quality-manager-monitor.service"
           and then Q.Hex (Invocation, 32) and then Q.Hex (Field ("_BOOT_ID"), 32)
           and then Field ("_EXE") /= "" and then Field ("_CMDLINE") /= ""
           and then GNAT.SHA256.Digest (Field ("_EXE") & ASCII.LF & Field ("_CMDLINE")) = Argument (2)
         then
            if Msg = "idle, previous invocation succeeded, timer waiting" then
               State := 'I';
            elsif Msg'Length = 86 and then Msg (1 .. 11) = "RESPONSIVE "
              and then Msg (22) = ' ' and then Q.Hex (Msg (23 .. 86))
              and then (for all C of Msg (12 .. 21) => C in '0' .. '9')
              and then Time - Seconds'Value (Msg (12 .. 21)) in 0 .. 10
            then
               State := 'R';
            end if;
         end if;
         if State = 'F' or else Slots (Slot) = '?' or else (State = 'R' and then Slots (Slot) = 'I') then
            Slots (Slot) := State;
         end if;
         Samples := Samples + 1;
         Require (Samples <= 12_000);
         Append (Records, Image (Stamp) & " " & State & " ");
         if State = 'F' then
            Append (Records, GNAT.SHA256.Digest (Line));
         else
            Append (Records, Field ("_BOOT_ID") & " " & Invocation & " " & Msg);
         end if;
         Append (Records, ASCII.LF);
      end;
   end Observe;

   procedure Read_Hour (Hour : Seconds) is
      Request : P.Request;
      Answer : P.Execution_Result;
      First : Positive := 1;
      Last : Natural;
   begin
      Request.Executable := U ("/usr/bin/journalctl");
      Request.Working_Directory := U ("/");
      Request.Timeout_Seconds := 15;
      Request.Output_Limit := 1_048_576;
      Request.Arguments :=
        [U ("--quiet"), U ("--no-pager"), U ("--output=json"),
         U ("--output-fields=MESSAGE,_EXE,_CMDLINE,_UID,_SYSTEMD_USER_UNIT,_SYSTEMD_INVOCATION_ID,_TRANSPORT"),
         U ("--since=@" & Image (Hour)), U ("--until=@" & Image (Hour + 3_599) & ".999999"),
         U ("_SYSTEMD_USER_UNIT=quality-manager-monitor.service"), U ("_UID=" & Argument (1))];
      P.Execute (Request, Answer);
      Require (Answer.Started and then not Answer.Cancelled and then not Answer.Timed_Out
               and then not Answer.Output_Exceeded and then Answer.Exit_Status = 0
               and then Length (Answer.Error_Output) = 0);
      while First <= Length (Answer.Standard_Output) loop
         Last := Index (Answer.Standard_Output, "" & ASCII.LF, First);
         Require (Last > First and then Last - First <= 16_384);
         Observe (Slice (Answer.Standard_Output, First, Last - 1), Hour);
         First := Last + 1;
      end loop;
   end Read_Hour;

   procedure Publish is
      Path : constant String := Argument (7) & "/monitor-" & Argument (3) & "-" & Image (Day);
      Bytes : constant String := "coordinator-monitor-v1 " & Image (Day) & " " & Argument (1) & " "
        & Argument (2) & " " & Argument (3) & ASCII.LF & Slots & ASCII.LF & To_String (Records);
      Status : R.Operation_Result;
   begin
      A.Write_Signed (Path, Argument (4), Argument (6), Bytes, Status);
      Require (Status.Kind = R.Success);
      A.Verify_Exact (Path, Argument (5), Argument (6), GNAT.SHA256.Digest (Bytes), Status);
      Require (Status.Kind = R.Success);
   end Publish;
begin
   Set_Exit_Status (Failure);
   if Argument_Count not in 3 | 7 then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
                            "UID COMMAND_SHA256 --last-hour | RUN [SECRET PUBLIC KEY_SHA256 DIR]");
      return;
   end if;
   Require (Argument (1)'Length in 1 .. 10 and then (for all C of Argument (1) => C in '0' .. '9')
            and then Q.Hex (Argument (2)) and then (Hourly or else Q.Hex (Argument (3)))
            and then (Argument_Count = 3 or else Q.Hex (Argument (6))));
   for H in Seconds range 0 .. Hours - 1 loop
      Read_Hour (Start + H * 3_600);
   end loop;
   if Hourly then Ada.Text_IO.Put ("diagnostic utc_hour=" & Image ((Start / 3_600) mod 24) & " "); end if;
   Ada.Text_IO.Put_Line ("utc_day=" & Image (Day) & " samples=" & Samples'Image
                         & " responsive=" & Ada.Strings.Fixed.Count (Slots, "R")'Image
                         & " idle=" & Ada.Strings.Fixed.Count (Slots, "I")'Image
                         & " failed=" & Ada.Strings.Fixed.Count (Slots, "F")'Image
                         & " missing=" & Ada.Strings.Fixed.Count (Slots, "?")'Image);
   Require (Samples > 0 and then (for some C of Slots => C in 'R' | 'I'));
   if Argument_Count = 7 then Publish; end if;
   Set_Exit_Status (Success);
exception
   when others =>
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "monitor evidence unavailable");
end QM_Collect_Monitor;
