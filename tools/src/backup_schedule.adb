with Ada.Calendar.Conversions;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Quality_Manager.Config;
with Quality_Manager.Results;
with QM_Backup_Inventory;

--  Single bounded invocation. The host clock supplies the time, never an operator argument.
procedure Backup_Schedule is
   package B renames QM_Backup_Inventory;
   package S renames B.Publication.Schedule;
   package R renames Quality_Manager.Results;
   use type R.Result_Kind;
   Settings : Quality_Manager.Config.Settings;
   Status : R.Operation_Result;
   Sources : B.Bindings;
   Result : S.Report;
begin
   if Argument_Count not in 8 .. 9 or else Argument (1) not in "preview" | "tick" | "prune"
     or else (Argument (1) = "prune") /= (Argument_Count = 9)
   then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
                            "usage: backup_schedule preview|tick|prune CONFIG DEPLOYMENT UUID_FILE "
                            & "COORDINATOR_ID ASSESSMENT_ID IMPROVEMENT_ID PROTECTED_SHA256_OR_DASH [TOKEN]");
      Set_Exit_Status (Failure);
      return;
   end if;
   Quality_Manager.Config.Load_Production (Argument (2), Argument (3), Settings, Status);
   if Status.Kind /= R.Success then raise B.Refused with R.Message (Status); end if;
   Sources := [(Settings.Coordinator_Database, To_Unbounded_String (Argument (5))),
               (Settings.Quality_Database, To_Unbounded_String (Argument (6))),
               (Settings.Improve_State, To_Unbounded_String (Argument (7)))];
   Result := S.Configured
     (Argument (2), Argument (3), Argument (4), Sources,
      S.Timestamp (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)),
      S.Action'Value (Argument (1)), (if Argument_Count = 9 then Argument (9) else ""),
      (if Argument (8) = "-" then "" else Argument (8)));
   Ada.Text_IO.Put_Line ("status=" & Result.State'Image & " retained=" & Result.Retained'Image);
   Ada.Text_IO.Put_Line ("leaf=" & To_String (Result.Leaf) & " sha256=" & To_String (Result.SHA256));
   if Length (Result.Approval) > 0 then Ada.Text_IO.Put_Line ("token=" & To_String (Result.Approval)); end if;
exception
   when Error : others =>
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "backup schedule refused: "
                            & Ada.Exceptions.Exception_Message (Error));
      Set_Exit_Status (Failure);
end Backup_Schedule;
