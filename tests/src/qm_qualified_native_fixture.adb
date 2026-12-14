with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Quality_Manager.Integration_Authority;
with Quality_Manager.Integration_Contexts;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Results;
with QM_Qualified_Integration_Fixture;

--  Simulates the native owner boundary only. It never counts as native or real-model qualification evidence.
procedure QM_Qualified_Native_Fixture is
   package C renames Quality_Manager.Integration_Contracts;
   use type Quality_Manager.Results.Result_Kind;

   function Read (Path : String) return String is
      File : Ada.Text_IO.File_Type;
      Value : Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (File) loop Append (Value, Ada.Text_IO.Get_Line (File)); end loop;
      Ada.Text_IO.Close (File);
      return To_String (Value);
   end Read;

   procedure Write (Path, Value : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Value);
      Ada.Text_IO.Close (File);
   end Write;

   function Option (Name : String) return String is
   begin
      for Index in 1 .. Ada.Command_Line.Argument_Count - 1 loop
         if Ada.Command_Line.Argument (Index) = "--" & Name then
            return Ada.Command_Line.Argument (Index + 1);
         end if;
      end loop;
      return "";
   end Option;

   Mode : constant String := (if Ada.Directories.Exists ("mode.txt") then Read ("mode.txt") else "normal");
   Context : Quality_Manager.Integration_Contexts.Context;
   Result : Quality_Manager.Results.Operation_Result;
   Reply : Unbounded_String;
begin
   if Ada.Command_Line.Argument_Count < 2 or else Ada.Command_Line.Argument (1) /= "work" then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   elsif Ada.Command_Line.Argument (2) = "capabilities" then
      Ada.Text_IO.Put
        ("{""schema_version"":1,""kind"":""work-capabilities"",""noninteractive"":true,"
         & """idempotent_operations"":true,""operation_lookup"":true,""workspace_isolation"":true,"
         & """semantic_conflict_resolution"":false,""commands"":[""inspect"",""execute"",""status"","
         & """cancel"",""recover"",""integrate"""
         & (if Mode = "legacy-only" then "]}" else
              ",""integrate-qualified""],""qualified_integration_contract"":""qualified-integration-v2""}"));
      return;
   elsif Ada.Command_Line.Argument (2) /= "integrate-qualified" then
      Write ("legacy-called.txt", "unsafe legacy invocation");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   Quality_Manager.Integration_Contexts.Decode (Read ("context.json"), Context, Result);
   pragma Assert (Result.Kind = Quality_Manager.Results.Success);
   pragma Assert (Option ("project") = To_String (Context.Native (C.Project_Directory)));
   pragma Assert (Option ("operation-id") = To_String (Context.Native (C.Execution_Operation)));
   pragma Assert (Option ("format") = "json");
   pragma Assert (Read (Option ("integration-request")) = C.Encode_Claim (Context.Native));
   if Ada.Directories.Exists ("native-outcome.json") then
      Ada.Text_IO.Put (Read ("native-outcome.json"));
      return;
   end if;
   Write ("authority-request.json", C.Encode_Request (Context.Native));
   Quality_Manager.Integration_Authority.Run
     (Read ("database.txt"), Ada.Directories.Full_Name ("authority-request.json"), Reply, Result);
   if Result.Kind /= Quality_Manager.Results.Success then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Quality_Manager.Results.Message (Result));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   pragma Assert (Length (Reply) > 0);
   pragma Assert (not Ada.Directories.Exists ("applied.txt"));
   Write ("applied.txt", "one explicitly simulated native application");
   Write ("native-outcome.json", QM_Qualified_Integration_Fixture.Outcome
     (Context.Native, Verification =>
        (if Mode in "verification-failed" | "failure-response-loss" then "failed" else "unavailable")));
   if Mode in "response-loss" | "failure-response-loss" then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   else Ada.Text_IO.Put (Read ("native-outcome.json"));
   end if;
end QM_Qualified_Native_Fixture;
