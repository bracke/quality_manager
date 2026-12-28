with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Real_Time;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Hostkit.Process;
with Quality_Manager.Config;
with Quality_Manager.Health.Heartbeats;
with Quality_Manager.Health.Supervisor;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Production;
with Quality_Manager.Release_Policy;
with Quality_Manager.Results;

--  Independent user service observer. An idle timer never produces a live reading.
procedure QM_Coordinator_Monitor is
   package C renames Ada.Command_Line;
   package P renames Quality_Manager.Integrations.Processes;
   package S renames Quality_Manager.Health.Supervisor;
   package R renames Quality_Manager.Results;
   package T renames Ada.Real_Time;
   use type R.Result_Kind;
   use type S.Finding;
   Assessment : constant Boolean := C.Argument_Count = 6 and then C.Argument (6) = "--assessment";
   Repair : constant Boolean := C.Argument_Count = 7 and then C.Argument (6) = "--repair";
   function Repair_Unit return String is (C.Argument (7));
   Settings : Quality_Manager.Config.Settings;
   Result : R.Operation_Result;
   Unverified : exception;

   procedure Require (Ok : Boolean) is
   begin
      if not Ok then raise Unverified; end if;
   end Require;

   procedure Emit (Message : String) is
      Invocation : constant String := Ada.Environment_Variables.Value ("INVOCATION_ID", "");
      Request : P.Request;
      Answer : P.Execution_Result;
   begin
      Ada.Text_IO.Put_Line (Message);
      Ada.Text_IO.Flush;
      if Ada.Environment_Variables.Value ("QM_MONITOR_JOURNAL", "") /= "1" then return; end if;
      --  Journald resolves executable identity from /proc asynchronously. Stay
      --  alive until this invocation's stdout entry has reached the journal.
      Require (Quality_Manager.Production.Hex (Invocation, 32));
      Request.Executable := To_Unbounded_String ("/usr/bin/journalctl");
      Request.Working_Directory := To_Unbounded_String ("/");
      Request.Timeout_Seconds := 2;
      Request.Output_Limit := 1_024;
      Request.Environment.Append
        (To_Unbounded_String ("XDG_RUNTIME_DIR=" & Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR")));
      Request.Arguments :=
        [To_Unbounded_String ("--user"), To_Unbounded_String ("--no-pager"), To_Unbounded_String ("--quiet"),
         To_Unbounded_String ("-n"), To_Unbounded_String ("1"), To_Unbounded_String ("-o"),
         To_Unbounded_String ("cat"), To_Unbounded_String ("_SYSTEMD_INVOCATION_ID=" & Invocation),
         To_Unbounded_String ("_TRANSPORT=stdout")];
      for Attempt in 1 .. 3 loop
         P.Execute (Request, Answer);
         Require (Answer.Started and then not Answer.Cancelled and then not Answer.Timed_Out
                  and then not Answer.Output_Exceeded and then Answer.Exit_Status = 0);
         if Answer.Standard_Output = Message & ASCII.LF then return; end if;
         if Attempt < 3 then delay 0.1; end if;
      end loop;
      raise Unverified;
   end Emit;

   function Show (Unit, Fields : String) return String is
      Request : P.Request;
      Answer : P.Execution_Result;
   begin
      Request.Executable := To_Unbounded_String ("/usr/bin/systemctl");
      Request.Working_Directory := To_Unbounded_String ("/");
      Request.Timeout_Seconds := 3;
      Request.Output_Limit := 8_192;
      Request.Environment.Append
        (To_Unbounded_String ("XDG_RUNTIME_DIR=" & Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR")));
      Request.Arguments :=
        [To_Unbounded_String (if Assessment then "--system" else "--user"),
         To_Unbounded_String ("show"), To_Unbounded_String ("--all"),
         To_Unbounded_String ("--property=" & Fields), To_Unbounded_String
           ((if Assessment then "quality-manager-assessment."
             elsif Repair then Repair_Unit & "." else "quality-manager.") & Unit)];
      P.Execute (Request, Answer);
      Require (Answer.Started and then not Answer.Cancelled and then not Answer.Timed_Out
               and then not Answer.Output_Exceeded and then Answer.Exit_Status = 0);
      return To_String (Answer.Standard_Output);
   end Show;

   function Field (Data, Key : String) return String is
      Lines : constant String := ASCII.LF & Data;
      Tag : constant String := ASCII.LF & Key & "=";
      Start : constant Natural := Ada.Strings.Fixed.Index (Lines, Tag);
      First : constant Positive := Start + Tag'Length;
      Last : constant Natural := Ada.Strings.Fixed.Index (Lines, "" & ASCII.LF, First);
   begin
      Require (Start > 0 and then Last > First and then Ada.Strings.Fixed.Count (Lines, Tag) = 1);
      return Lines (First .. Last - 1);
   end Field;

   function Service return String is
     (Show ("service",
            "MainPID,Result,ActiveState,SubState,InvocationID,ExecMainStatus,ExecMainExitTimestampMonotonic"
            & (if Assessment then ",ConditionTimestampMonotonic,ConditionResult" else "")));

   --  An empty queue skips the assessment service before it opens storage.
   --  This can only establish idle status, never a live heartbeat.
   function Idle_Check (Data : String; Last : Long_Long_Integer) return Long_Long_Integer is
      use Ada.Directories;
      State : constant String := To_String (Settings.Production.State_Directory);
      Queue : constant String := State & "/supervision/";
      Home : constant String := Ada.Environment_Variables.Value ("HOME");
      Watcher : constant String := Show ("path", "ActiveState,SubState,Result");
   begin
      Require (Field (Watcher, "ActiveState") = "active" and then Field (Watcher, "SubState") = "waiting"
               and then Field (Watcher, "Result") = "success"
               and then Exists (Home & "/.config/quality-manager/isolated-assessment.enabled")
               and then not Exists (Home & "/.config/systemd/user/timers.target.wants/quality-manager.timer")
               and then Kind (Queue) = Directory
               and then not Exists (Queue & "intent.json") and then not Exists (Queue & "request.json")
               and then not Exists (Queue & "grant"));
      if Field (Data, "ConditionResult") = "no" then
         declare
            Checked : constant Long_Long_Integer := Long_Long_Integer'Value
              (Field (Data, "ConditionTimestampMonotonic"));
         begin
            Require (Last > 0 and then Checked >= Last);
            return Checked;
         end;
      end if;
      return Last;
   end Idle_Check;

   procedure Check (Data : String) is
      PID : constant Natural := Natural'Value (Field (Data, "MainPID"));
      Invocation : constant String := Field (Data, "InvocationID");
      State : constant String := Field (Data, "ActiveState");
   begin
      Require (Field (Data, "Result") = "success" and then Quality_Manager.Production.Hex (Invocation, 32));
      if Repair then Require (PID > 0); end if;
      if PID = 0 then
         declare
            Timer : constant String := Show ("timer", "ActiveState,SubState,Result");
            Last : constant Long_Long_Integer := Long_Long_Integer'Value
              (Field (Data, "ExecMainExitTimestampMonotonic"));
            Checked : constant Long_Long_Integer := (if Assessment then Idle_Check (Data, Last) else Last);
            Whole : T.Seconds_Count;
            Fraction : T.Time_Span;
            Now : Long_Long_Integer;
         begin
            T.Split (T.Clock, Whole, Fraction);
            Now := Long_Long_Integer (Whole) * 1_000_000 + Long_Long_Integer (T.To_Duration (Fraction) * 1_000_000);
            Require (State = "inactive" and then Field (Data, "SubState") = "dead"
                     and then Field (Data, "ExecMainStatus") = "0"
                     and then Field (Timer, "ActiveState") = "active"
                     and then Field (Timer, "SubState") = "waiting" and then Field (Timer, "Result") = "success"
                     and then Checked > 0 and then Checked <= Now and then Now - Checked <= 420_000_000
                     and then Service = Data);
            Emit ("idle, previous invocation succeeded, timer waiting");
            return;
         end;
      end if;
      Require (State in "activating" | "active" and then Field (Data, "SubState") in "start" | "running");
      declare
         Expected : constant S.Registration :=
           (1, Settings.Production.Deployment_Identity, To_Unbounded_String (C.Argument (3)),
            To_Unbounded_String (Hostkit.Process.Identity_Of (PID)), PID);
         Reading : constant S.Observation := Quality_Manager.Health.Heartbeats.Observe
           ((if Repair then Ada.Environment_Variables.Value ("XDG_RUNTIME_DIR") & "/" & Repair_Unit
             else To_String (Settings.Production.State_Directory)), Invocation, C.Argument (4), C.Argument (3),
            Settings.Production, Expected);
      begin
         Require (Reading.Result.Kind = R.Success and then Service = Data);
         Emit (Reading.Diagnosis'Image & Reading.Check.Observed'Image & " " & To_String (Reading.Check.Evidence));
         Require (Reading.Diagnosis = S.Responsive);
      end;
   end Check;
begin
   C.Set_Exit_Status (C.Failure);
   if Repair then
      Require (Repair_Unit in "quality-manager-repair-execute" | "quality-manager-audit-execute"
               | "quality-manager-low-risk-ada_quality"
               | "quality-manager-low-risk-ada_quality_summary" | "quality-manager-low-risk-improve"
               | "quality-manager-low-risk-model_runner" | "quality-manager-low-risk-quality_manager");
   elsif C.Argument_Count /= 5 and then not Assessment then
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "usage: qm_coordinator_monitor CONFIG DEPLOYMENT STORE PIN SHA [--assessment | --repair UNIT]");
      return;
   end if;
   Require (Quality_Manager.Production.Hex (C.Argument (4)) and then C.Argument (3) /= "");
   Require (GNAT.SHA256.Digest (Quality_Manager.Release_Policy.Read_Regular_File (C.Argument (1))) = C.Argument (5));
   Quality_Manager.Config.Load_Production (C.Argument (1), C.Argument (2), Settings, Result);
   Require (Result.Kind = R.Success);
   Require (GNAT.SHA256.Digest (Quality_Manager.Release_Policy.Read_Regular_File (C.Argument (1))) = C.Argument (5));
   Check (Service);
   C.Set_Exit_Status (C.Success);
exception
   when Unverified | Constraint_Error | Ada.Directories.Name_Error | Ada.Directories.Use_Error =>
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "coordinator health unverified");
end QM_Coordinator_Monitor;
