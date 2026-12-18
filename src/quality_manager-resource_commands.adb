with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Quality_Manager.Storage;
with Quality_Manager.Scheduler;

package body Quality_Manager.Resource_Commands is
   use Results;
   procedure Run
     (Arguments : CLI.Argument_Vectors.Vector; Reply : out Unbounded_String; Result : out Operation_Result) is
      function Arg (N : Positive) return String is
        (if N <= Arguments.Last_Index then Arguments.Element (N) else "");
      DB : Storage.Store;
      Closed : Operation_Result;
      Kind : Scheduler.Work_Resource;
   begin
      Reply := Null_Unbounded_String;
      Result := Make_Result (Invalid_Request, "invalid resources command, see resources --help");
      if Arg (1) /= "resources" then return; end if;
      if Arguments.Last_Index = 2 and then Arg (2) = "--help" then
         Reply := To_Unbounded_String
           ("resources show --database PATH --work ID --project KEY --kind assessment|agent|integration");
         Result := Make_Result (Success);
         return;
      end if;
      if Arguments.Last_Index /= 10 or else Arg (2) /= "show" or else Arg (3) /= "--database"
        or else Arg (4) = "" or else Arg (5) /= "--work" or else Arg (6) = ""
        or else Arg (7) /= "--project" or else Arg (8) = "" or else Arg (9) /= "--kind"
      then return; end if;
      if Arg (10) = "assessment" then Kind := Scheduler.Assessment_Resource;
      elsif Arg (10) = "agent" then Kind := Scheduler.Agent_Resource;
      elsif Arg (10) = "integration" then Kind := Scheduler.Integration_Resource;
      else return;
      end if;
      Storage.Open (DB, Arg (4), False, Result, Require_Existing => True);
      if Result.Kind /= Success then return; end if;
      Storage.Explain_Capacity (DB, Scheduler.Job_Key (Arg (6), Arg (8), Kind), Reply, Result);
      Storage.Close (DB, Closed);
      if Result.Kind = Success then Result := Closed; end if;
      if Result.Kind /= Success then Reply := Null_Unbounded_String; end if;
   end Run;
end Quality_Manager.Resource_Commands;
