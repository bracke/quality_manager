separate (Quality_Manager_Test_Suite)
procedure Test_Deployment_Durability (Item : in out Fixture) is
   pragma Unreferenced (Item);
   Trace_Path : constant String := "/tmp/qm-phase12-installation-sync.trace";
   Request : Quality_Manager.Integrations.Processes.Request;
   Outcome : Quality_Manager.Integrations.Processes.Execution_Result;
   File : Ada.Text_IO.File_Type;
   Parent : Unbounded_String;
   File_Synced, Directory_Synced : Boolean := False;
begin
   if Ada.Directories.Exists (Trace_Path) then Ada.Directories.Delete_File (Trace_Path); end if;
   Request.Executable := To_Unbounded_String ("/usr/bin/strace");
   for Argument of Quality_Manager.CLI.Argument_Vectors.Vector'
     (["-f", "-y", "-e", "trace=fsync", "-o", Trace_Path,
       Ada.Directories.Current_Directory & "/bin/quality_manager_tests", "deployment installation"])
   loop
      Request.Arguments.Append (To_Unbounded_String (Argument));
   end loop;
   Request.Working_Directory := To_Unbounded_String (Ada.Directories.Current_Directory);
   Request.Environment.Append (To_Unbounded_String
     ("PATH=" & Ada.Environment_Variables.Value ("PATH", "/usr/bin:/bin")));
   Request.Timeout_Seconds := 180;
   Quality_Manager.Integrations.Processes.Execute (Request, Outcome);
   Assert (Outcome.Started and then not Outcome.Timed_Out and then Outcome.Exit_Status = 0,
           "real syscall observation requires a completed isolated installation/recovery test: "
           & To_String (Outcome.Standard_Output) & To_String (Outcome.Error_Output));
   Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Trace_Path);
   while not Ada.Text_IO.End_Of_File (File) loop
      declare
         Line : constant String := Ada.Text_IO.Get_Line (File);
         First : constant Natural := Ada.Strings.Fixed.Index (Line, "</tmp/qm-phase12-deployment-inspection/releases/");
         Last : constant Natural := Ada.Strings.Fixed.Index (Line, "/bin/quality-manager>");
      begin
         if Ada.Strings.Fixed.Index (Line, "fsync(") > 0 and then Ada.Strings.Fixed.Index (Line, "= 0") > 0 then
            if First > 0 and then Last > First then
               File_Synced := True;
               Parent := To_Unbounded_String (Line (First .. Last + 3) & ">");
            elsif File_Synced and then Ada.Strings.Fixed.Index (Line, To_String (Parent)) > 0 then
               Directory_Synced := True;
            end if;
         end if;
      end;
   end loop;
   Ada.Text_IO.Close (File);
   Assert (File_Synced and then Directory_Synced,
           "recovery must fsync the adopted published binary and then its directory before committing intent");
exception
   when others =>  --  AQ: audited exception boundary
      if Ada.Text_IO.Is_Open (File) then Ada.Text_IO.Close (File); end if;
      raise;
end Test_Deployment_Durability;
