with Ada.Directories;
with Ada.Text_IO;
with Hostkit.FS;

separate (Quality_Manager.Integrations.Runner)
procedure Integrate_Qualified
  (Item : Adapter; Expected : Quality_Manager.Integration_Contracts.Binding;
   Response : out JSON_CLI.Response; Timeout_Seconds : Positive := 3_600) is
   package C renames Quality_Manager.Integration_Contracts;
   Directory, Path : Unbounded_String;
   File : Ada.Text_IO.File_Type;
   Args : Processes.String_Vectors.Vector;
   Capabilities_Response : JSON_CLI.Response;

   procedure Cleanup is
   begin
      if Ada.Text_IO.Is_Open (File) then Ada.Text_IO.Close (File); end if;
      if Length (Path) > 0 and then not Hostkit.FS.Delete_File (To_String (Path)) then
         Append (Response.Diagnostics, "qualified claim cleanup failed: " & To_String (Path) & ASCII.LF);
      end if;
      if Length (Directory) > 0 and then not Hostkit.FS.Delete_Empty_Directory (To_String (Directory)) then
         Append (Response.Diagnostics, "qualified exchange cleanup failed: " & To_String (Directory) & ASCII.LF);
      end if;
   end Cleanup;
begin
   Response := (others => <>);
   Response.Status := C.Validate (Expected);
   if Response.Status.Kind /= Success then return; end if;
   Capabilities (Item, Capabilities_Response);
   Validate_Qualified_Capabilities (Capabilities_Response, Response.Status);
   if Response.Status.Kind /= Success then return; end if;
   Directory := To_Unbounded_String (Hostkit.FS.Create_Temporary_Directory ("qm-qualified-integration-"));
   if Length (Directory) = 0 then
      Response.Status := Make_Result (Execution_Error, "private native exchange is unavailable", "qm.runner.exchange");
      return;
   end if;
   Path := Directory & "/claim.json";
   Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, To_String (Path));
   Ada.Text_IO.Put (File, C.Encode_Claim (Expected));
   Ada.Text_IO.Close (File);
   if not Hostkit.FS.Make_Private (To_String (Path)) then
      Response.Status := Make_Result (Execution_Error, "native claim could not be kept private", "qm.runner.claim");
      Cleanup;
      return;
   end if;
   Args.Append (To_Unbounded_String ("work"));
   Args.Append (To_Unbounded_String ("integrate-qualified"));
   Args.Append (To_Unbounded_String ("--project"));
   Args.Append (Expected (C.Project_Directory));
   Args.Append (To_Unbounded_String ("--operation-id"));
   Args.Append (Expected (C.Execution_Operation));
   Args.Append (To_Unbounded_String ("--integration-request"));
   Args.Append (Path);
   Invoke (Item, Args, "qualified-integration-outcome-v1", Response, Timeout_Seconds);
   Cleanup;
exception
   when Ada.Directories.Name_Error | Ada.Directories.Use_Error | Ada.Text_IO.Device_Error =>
      Cleanup;
      Response := (others => <>);
      Response.Status := Make_Result (Execution_Error, "native qualified exchange failed", "qm.runner.exchange-io");
end Integrate_Qualified;
