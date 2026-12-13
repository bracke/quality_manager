separate (Quality_Manager_Test_Suite.Test_Integration_Authority.Test_Qualified_Dispatch.Test_Qualified_Recovery)
procedure Check_Authority_Service is
   Directory : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-recovery-authority-service-test-");
   Request : Quality_Manager.Integrations.Processes.Request;
   Response : Quality_Manager.Integrations.Processes.Execution_Result;
   Payload : constant String := RC.Encode_Request (Recovery_Context.Native);
   Database_Path : constant String := S.Location (Local_Store);
   Options : Quality_Manager.CLI.Options;
   Arguments : Quality_Manager.CLI.Argument_Vectors.Vector;
   Local_Reply : Unbounded_String;

   procedure Write (Raw : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Directory & "/request.json");
      Ada.Text_IO.Put (File, Raw);
      Ada.Text_IO.Close (File);
   end Write;

   procedure Invoke_CLI is
   begin
      Quality_Manager.Integrations.Processes.Execute (Request, Response);
   end Invoke_CLI;

   procedure Invoke_Service is
   begin
      Quality_Manager.Integration_Authority.Run_Recovery
        (Database_Path, Directory & "/request.json", Local_Reply, Result);
   end Invoke_Service;

   procedure Service (Raw : String; Expected : Result_Kind := Success) is
      Actual : Operation_Result;
      procedure Invoke is
      begin
         Invoke_Service;
         Actual := Result;
      end Invoke;
   begin
      Write (Raw);
      S.With_Independent_Writer (Local_Store, Invoke'Access, Result);
      Check ("recovery authority service restores independent database handle");
      Result := Actual;
      Check ("independent bounded recovery authority", Expected);
      Assert ((Length (Local_Reply) > 0) = (Expected = Success), "recovery service clears prior replies on failure");
      if Expected = Success then
         Assert (Local_Reply = First_Reply, "recovery service preserves original decision");
      end if;
   end Service;
begin
   Assert (Directory'Length > 0, "recovery authority service has a private request directory");
   Arguments := ["authorize-recovery", "--database", Database_Path, "--request", Directory & "/request.json",
                 "--format", "json"];
   Quality_Manager.CLI.Parse (Arguments, Options, Result);
   Check ("explicit recovery authority CLI");
   Assert (Options.Command = Quality_Manager.CLI.Authorize_Recovery_Command and then not Options.Config_Explicit,
           "recovery authority bypasses implicit production configuration");
   for Invalid in 1 .. 5 loop
      declare
         Changed : Quality_Manager.CLI.Argument_Vectors.Vector := Arguments;
      begin
         case Invalid is
            when 1 => Changed.Append ("--config"); Changed.Append ("production.toml");
            when 2 => Changed.Append ("--project"); Changed.Append ("another-project");
            when 3 => Changed.Append ("--dry-run");
            when 4 => Changed.Append ("--once");
            when 5 => Changed.Replace_Element (7, "text");
         end case;
         Quality_Manager.CLI.Parse (Changed, Options, Result);
         Check ("recovery authority refuses extra configuration or non-JSON output", Invalid_Request);
      end;
   end loop;
   Write (Payload);
   Request.Executable := To_Unbounded_String (Ada.Directories.Full_Name ("../bin/quality-manager"));
   Request.Working_Directory := To_Unbounded_String (Directory);
   Request.Timeout_Seconds := 15;
   for Argument of Arguments loop Request.Arguments.Append (To_Unbounded_String (Argument)); end loop;
   S.With_Independent_Writer (Local_Store, Invoke_CLI'Access, Result);
   Check ("yield coordinator lock to real recovery authority process");
   Assert (Response.Started and then not Response.Timed_Out and then Response.Exit_Status = 0
           and then To_String (Response.Standard_Output) = To_String (First_Reply) & ASCII.LF,
           "actual recovery authority CLI returns original exact authorization: " & To_String (Response.Error_Output));
   Service (Payload);
   Service ([1 .. RC.Maximum_Request_Bytes - Payload'Length - 1 => ' '] & Payload);
   Service ([1 .. RC.Maximum_Request_Bytes - Payload'Length => ' '] & Payload, Integrity_Error);
   --  Ada.Text_IO closes the written request with one newline: the previous two cases are exactly bound and bound+1.
   Service ("{}", Integrity_Error);
   Service (C.Encode_Request (Context.Native), Incompatible_Contract);
   Ada.Directories.Delete_Tree (Directory);
end Check_Authority_Service;
