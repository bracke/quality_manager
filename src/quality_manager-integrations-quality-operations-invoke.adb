separate (Quality_Manager.Integrations.Quality.Operations)
procedure Invoke
  (Item : Adapter; Command : String; Arguments : Processes.String_Vectors.Vector;
   Profile : String; Response : out JSON_CLI.Response) is
   Args : Processes.String_Vectors.Vector;

   procedure Validate_Error is
      Doc : Document;
   begin
      Parse (To_String (Response.Document), Doc);
      Require (Doc.Length (Doc.Root) = 7);
      Require (Text (Doc, Doc.Root, "kind") = "assessment-operation-error");
      Require (Text (Doc, Doc.Root, "classification") = "error");
      Require (Text (Doc, Doc.Root, "command") = Command);
      declare
         Code : constant String := Text (Doc, Doc.Root, "code");
         Message : constant String := Text (Doc, Doc.Root, "message");
         Kind : Result_Kind;
         Exit_Code : Integer;
      begin
         Require (Message'Length in 1 .. 1_024);
         if Code = "busy" then Kind := Temporarily_Unavailable; Exit_Code := 3;
         elsif Code = "lease_lost" then Kind := Stale_Evidence; Exit_Code := 3;
         elsif Code = "execution_error" then Kind := Execution_Error; Exit_Code := 3;
         elsif Code = "invalid_request" then Kind := Invalid_Request; Exit_Code := 2;
         elsif Code = "unsupported_contract" then Kind := Incompatible_Contract; Exit_Code := 4;
         elsif Code = "operation_conflict" then Kind := Integrity_Error; Exit_Code := 4;
         elsif Code = "storage_error" then Kind := Integrity_Error; Exit_Code := 4;
         elsif Code = "not_found" then Kind := Not_Found; Exit_Code := 4;
         else raise Invalid_Contract;
         end if;
         Require (Response.Exit_Status = Exit_Code);
         Response.Status := Make_Result (Kind, Message, "aq.operation." & Code);
      end;
   end Validate_Error;
begin
   Args.Append (To_Unbounded_String ("assessment-operation"));
   Args.Append (To_Unbounded_String (Command));
   if Command /= "capabilities" then
      Args.Append (To_Unbounded_String ("--database"));
      Args.Append (Item.Database_Path);
   end if;
   if Command in "request" | "start" | "recover" then
      if Length (Item.Policy_Path) > 0 then
         Args.Append (To_Unbounded_String ("--policy"));
         Args.Append (Item.Policy_Path);
      end if;
      if Profile /= "" then
         Args.Append (To_Unbounded_String ("--profile"));
         Args.Append (To_Unbounded_String (Profile));
      end if;
   end if;
   for Argument of Arguments loop Args.Append (Argument); end loop;
   JSON_CLI.Execute
     (To_String (Item.Executable), Args, To_String (Item.Working_Directory), Item.Environment,
      JSON_CLI.Assessment_Operation_Contract, 1,
      (if Command in "start" | "recover" then Item.Assessment_Timeout_Seconds else 3_600),
      32_768, Response);
   if Diagnostic_Strings.Length (Response.Status.Upstream_Code) > 0 then return; end if;
   if Response.Exit_Status not in 0 | 2 | 3 | 4 then
      declare
         Detail : constant String := To_String (Response.Diagnostics);
      begin
         Response.Status := Make_Result
           (Execution_Error, "unexpected assessment producer exit " & Response.Exit_Status'Image & ": " &
            Detail (Detail'First .. Natural'Min (Detail'Last, Detail'First + 511)), "qm.quality.exit");
         return;
      end;
   end if;
   if Response.Exit_Status in 2 | 3 | 4 and then Length (Response.Document) > 0 then
      declare
         Doc : Document;
      begin
         Parse (To_String (Response.Document), Doc);
         if Text (Doc, Doc.Root, "kind") = "assessment-operation-error" then Validate_Error; end if;
      end;
   end if;
exception
   when Invalid_Contract | Constraint_Error =>
      Response.Status := Make_Result
        (Incompatible_Contract, "invalid assessment operation error contract", "qm.quality.error");
end Invoke;
