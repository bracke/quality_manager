with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Quality_Manager.Config;
with Quality_Manager.Schemas;

package body Quality_Manager.Integrations.JSON_CLI is
   use type Quality_Manager.Results.Result_Kind;
   use Quality_Manager.Results;

   function Ada_Quality_Exit_Result (Code : Integer) return Operation_Result is
   begin
      case Code is
         when 0      => return Make_Result (Success);
         when 1      => return Make_Result (Negative_Result, "quality assessment found violations");
         when 2      => return Make_Result (Invalid_Request, "Ada Quality rejected the request");
         when 3      => return Make_Result (Stale_Evidence, "quality evidence is incomplete or unavailable");
         when 4      => return Make_Result (Integrity_Error, "Ada Quality database or evidence failure");
         when others => return Make_Result (Execution_Error, "unknown Ada Quality exit status");
      end case;
   end Ada_Quality_Exit_Result;

   function Assessment_Operation_Exit_Result (Code : Integer) return Operation_Result is
   begin
      case Code is
         when 0 => return Make_Result (Success);
         when 2 => return Make_Result (Invalid_Request, "assessment operation rejected the request");
         when 3 => return Make_Result (Temporarily_Unavailable, "assessment operation requires reconciliation");
         when 4 => return Make_Result (Incompatible_Contract, "assessment operation contract or storage refusal");
         when others => return Make_Result (Execution_Error, "unknown assessment operation exit status");
      end case;
   end Assessment_Operation_Exit_Result;

   function Summary_Exit_Result (Code : Integer) return Operation_Result is
   begin
      case Code is
         when 0      => return Make_Result (Success);
         when 1      => return Make_Result (Negative_Result, "Summary fail-on condition holds");
         when 2      => return Make_Result (Invalid_Request, "Summary rejected the request");
         when 3      => return Make_Result (Execution_Error, "Summary reporting failed");
         when 4      => return Make_Result (Integrity_Error, "Summary database failure");
         when others => return Make_Result (Execution_Error, "unknown Summary exit status");
      end case;
   end Summary_Exit_Result;

   function Improve_Exit_Result (Code : Integer) return Operation_Result is
   begin
      case Code is
         when 0      => return Make_Result (Success);
         when 1      => return Make_Result (Negative_Result, "Improve reports unresolved work");
         when 2      => return Make_Result (Invalid_Request, "Improve rejected the request");
         when 3      => return Make_Result (Temporarily_Unavailable, "Improve dependency is unavailable");
         when 4      => return Make_Result (Execution_Error, "Improve operation failed");
         when 130    => return Make_Result (Interrupted, "Improve operation was interrupted");
         when others => return Make_Result (Execution_Error, "unknown Improve exit status");
      end case;
   end Improve_Exit_Result;

   function Model_Runner_Base_Exit_Result (Code : Integer) return Operation_Result is
   begin
      case Code is
         when 0      => return Make_Result (Success);
         when 2      => return Make_Result (Invalid_Request, "model_runner rejected the request");
         when 3      => return Make_Result (Execution_Error, "model_runner model execution failed");
         when 4      => return Make_Result (Incompatible_Contract, "model_runner operation is unsupported");
         when others => return Make_Result (Execution_Error, "unknown model_runner exit status");
      end case;
   end Model_Runner_Base_Exit_Result;

   function Model_Runner_Extended_Exit_Result (Code : Integer) return Operation_Result is
   begin
      case Code is
         when 5      => return Make_Result (Temporarily_Unavailable, "model_runner resource is unavailable");
         when 6      => return Make_Result (Negative_Result, "model_runner native work did not succeed");
         when 7      => return Make_Result (Interrupted, "model_runner operation was interrupted");
         when 8      => return Make_Result (Execution_Error, "model_runner internal operation failed");
         when others => return Make_Result (Execution_Error, "unknown model_runner exit status");
      end case;
   end Model_Runner_Extended_Exit_Result;

   function Model_Runner_Exit_Result (Code : Integer) return Operation_Result is
   begin
      case Code is
         when 0 .. 4 => return Model_Runner_Base_Exit_Result (Code);
         when others => return Model_Runner_Extended_Exit_Result (Code);
      end case;
   end Model_Runner_Exit_Result;

   function Exit_Result (Contract : Exit_Contract; Code : Integer) return Operation_Result is
     (case Contract is
         when Ada_Quality_Contract => Ada_Quality_Exit_Result (Code),
         when Assessment_Operation_Contract => Assessment_Operation_Exit_Result (Code),
         when Summary_Contract => Summary_Exit_Result (Code),
         when Improve_Contract => Improve_Exit_Result (Code),
         when Model_Runner_Contract => Model_Runner_Exit_Result (Code));

   procedure Execute
     (Executable        : String;
      Arguments         : Quality_Manager.Integrations.Processes.String_Vectors.Vector;
      Working_Directory : String;
      Environment       : Quality_Manager.Integrations.Processes.String_Vectors.Vector;
      Contract          : Exit_Contract;
      Schema_Version    : Positive;
      Timeout_Seconds   : Natural;
      Output_Limit      : Positive;
      Result            : out Response;
      Discriminator_Name  : String := "";
      Discriminator_Value : String := "";
      Cancelled         : Quality_Manager.Integrations.Processes.Cancellation_Check := null) is
      Request : Quality_Manager.Integrations.Processes.Request;
      Process : Quality_Manager.Integrations.Processes.Execution_Result;
      JSON_Status : Operation_Result;
   begin
      Request.Executable := To_Unbounded_String (Executable);
      Request.Arguments := Arguments;
      Request.Working_Directory := To_Unbounded_String (Working_Directory);
      Request.Environment := Environment;
      Request.Timeout_Seconds := Timeout_Seconds;
      Request.Output_Limit := Output_Limit;
      Request.Cancelled := Cancelled;
      Quality_Manager.Integrations.Processes.Execute (Request, Process);
      Result :=
        (Status => Make_Result (Execution_Error, "process did not start"),
         Exit_Status => Process.Exit_Status,
         Document => Process.Standard_Output,
         Diagnostics => Process.Error_Output);
      if Process.Cancelled then
         Result.Status := Make_Result (Interrupted, "process cancelled", "qm.process.cancelled");
         return;
      elsif not Process.Started then
         return;
      elsif Process.Output_Exceeded then
         Result.Status := Make_Result (Execution_Error, "process output limit exceeded", "qm.process.output-limit");
         return;
      elsif Process.Timed_Out then
         Result.Status := Make_Result (Temporarily_Unavailable, "process deadline exceeded", "qm.process.timeout");
         return;
      elsif not Quality_Manager.Config.Is_Valid_UTF_8 (To_String (Process.Standard_Output))
        or else not Quality_Manager.Config.Is_Valid_UTF_8 (To_String (Process.Error_Output))
      then
         Result.Status := Make_Result (Incompatible_Contract, "process output is not valid UTF-8", "qm.process.utf8");
         return;
      end if;

      Result.Status := Exit_Result (Contract, Process.Exit_Status);
      if Contract = Assessment_Operation_Contract and then Process.Exit_Status in 2 | 3 | 4 then
         if Length (Process.Standard_Output) = 0 then
            Result.Document := Process.Error_Output;
         end if;
      elsif Result.Status.Kind not in Success | Negative_Result | Stale_Evidence then
         return;
      end if;
      Quality_Manager.Schemas.Validate_Versioned_JSON
        (To_String (Result.Document), Schema_Version, JSON_Status,
         Discriminator_Name, Discriminator_Value);
      if JSON_Status.Kind /= Success then
         Result.Status :=
           (if Contract = Assessment_Operation_Contract then
              Make_Result (Incompatible_Contract, "invalid assessment operation JSON", "qm.quality.json")
            else JSON_Status);
      end if;
   end Execute;
end Quality_Manager.Integrations.JSON_CLI;
