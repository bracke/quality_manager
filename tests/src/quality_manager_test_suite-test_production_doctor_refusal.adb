separate (Quality_Manager_Test_Suite)
procedure Test_Production_Doctor_Refusal (Item : in out Fixture) is
   pragma Unreferenced (Item);
   Config_Path : constant String := "/tmp/qm-phase12-production-doctor.json";
   Fixture_Path : constant String := Ada.Directories.Current_Directory & "/bin/qm_adapter_fixture";
   File : Ada.Text_IO.File_Type;
   Text : Unbounded_String;
   Doc : Jsonlib.Documents.Document;
   Error : Jsonlib.Errors.Error_Info;
   Request : Quality_Manager.Integrations.Processes.Request;
   Outcome : Quality_Manager.Integrations.Processes.Execution_Result;
begin
   Assert (not Ada.Directories.Exists ("/tmp/qm-production-config-fixture"),
           "missing deployment root is an explicit isolated test precondition");
   Ada.Text_IO.Open (File, Ada.Text_IO.In_File, "fixtures/phase12-production-config.json");
   while not Ada.Text_IO.End_Of_File (File) loop
      Append (Text, Ada.Text_IO.Get_Line (File) & ASCII.LF);
   end loop;
   Ada.Text_IO.Close (File);
   Jsonlib.Parsers.Parse (To_String (Text), Doc, Error);
   Assert (not Jsonlib.Errors.Failed (Error), "production fixture is valid JSON");
   Doc.Set_Member (Doc.Member (Doc.Root, "runtime"), "model_runner", Doc.New_String (Fixture_Path));
   Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Config_Path);
   Ada.Text_IO.Put (File, Jsonlib.Serializers.To_String (Doc));
   Ada.Text_IO.Close (File);
   Request.Executable := To_Unbounded_String (Ada.Directories.Current_Directory & "/../bin/quality-manager");
   Request.Arguments := [To_Unbounded_String ("--config"), To_Unbounded_String (Config_Path),
                         To_Unbounded_String ("doctor"), To_Unbounded_String ("--format"),
                         To_Unbounded_String ("json")];
   Request.Working_Directory := To_Unbounded_String (Ada.Directories.Current_Directory);
   Request.Environment.Append
     (To_Unbounded_String ("PATH=" & Ada.Environment_Variables.Value ("PATH", "/usr/bin:/bin")));
   if Ada.Environment_Variables.Exists ("HOME") then
      Request.Environment.Append (To_Unbounded_String ("HOME=" & Ada.Environment_Variables.Value ("HOME")));
   end if;
   Request.Timeout_Seconds := 30;
   Quality_Manager.Integrations.Processes.Execute (Request, Outcome);
   Ada.Directories.Delete_File (Config_Path);
   Assert (Outcome.Started and then not Outcome.Timed_Out and then not Outcome.Output_Exceeded,
           "bounded production doctor invocation completed");
   Assert (Outcome.Exit_Status /= 0,
           "production doctor must refuse a missing deployment despite valid model runner capabilities: "
           & To_String (Outcome.Standard_Output) & To_String (Outcome.Error_Output));
   Assert (not Ada.Directories.Exists ("/tmp/qm-production-config-fixture"),
           "deployment inspection must never create missing state");
end Test_Production_Doctor_Refusal;
