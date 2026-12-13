with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Jsonlib.Serializers;
with Quality_Manager.Recovery_Contracts;
with Quality_Manager.Integration_Authority;
with Quality_Manager.Results;

--  Explicit simulated owner transport; this fixture never writes project source or grants native authority.
procedure QM_Recovery_Native_Fixture is
   package R renames Quality_Manager.Recovery_Contracts;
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

   procedure Write (Path, Raw : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Raw);
      Ada.Text_IO.Close (File);
   end Write;

   function Mode return String is
     (if Ada.Directories.Exists ("mode.txt") then Read ("mode.txt") else "normal");

   procedure Evidence is
      Value : R.Binding;
      Result : Quality_Manager.Results.Operation_Result;
      Payload : Unbounded_String := To_Unbounded_String
        ("{""schema_version"":" & (if Mode = "evidence-version" then "2" else "1")
         & ",""kind"":""native-recovery-evidence-v1""");
      procedure Put (Name, Raw : String) is
      begin
         Append (Payload, ",""" & Name & """:""" & Jsonlib.Serializers.Escape (Raw) & '"');
      end Put;
   begin
      pragma Assert
        (Ada.Command_Line.Argument_Count = 6 and then Ada.Command_Line.Argument (3) = "--integration-operation"
         and then Ada.Command_Line.Argument (5) = "--format" and then Ada.Command_Line.Argument (6) = "json");
      R.Decode_Request (Read ("expected.json"), Value, Result);
      pragma Assert (Result.Kind = Quality_Manager.Results.Success);
      pragma Assert (Ada.Command_Line.Argument (2) = To_String (Value (R.Project_Directory)));
      pragma Assert (Ada.Command_Line.Argument (4) = To_String (Value (R.Integration_Operation)));
      Put ("integration_operation", To_String (Value (R.Integration_Operation)));
      Put ("integration_request",
           (if Mode = "evidence-original" then "substituted-original" else To_String (Value (R.Integration_Request))));
      Put ("preimage_sha256", (if Mode = "evidence-hash" then "bad-hash" else To_String (Value (R.Preimage_SHA256))));
      Put ("configuration", (if Mode = "evidence-empty" then "" else To_String (Value (R.Configuration))));
      Put ("issuer", (if Mode = "evidence-control" then "bad" & ASCII.LF else To_String (Value (R.Issuer))));
      if Mode /= "evidence-missing" then Put ("verifier_sha256", To_String (Value (R.Verifier_SHA256))); end if;
      if Mode = "evidence-extra" then Put ("unknown", "extra"); end if;
      Append (Payload, '}');
      Ada.Text_IO.Put (To_String (Payload));
   end Evidence;
begin
   if Ada.Command_Line.Argument_Count > 0 and then Ada.Command_Line.Argument (1) = "--project" then
      Evidence;
      return;
   end if;
   pragma Assert (Ada.Command_Line.Argument_Count >= 2 and then Ada.Command_Line.Argument (1) = "work");
   if Ada.Command_Line.Argument (2) = "capabilities" then
      Ada.Text_IO.Put
        ("{""schema_version"":1,""kind"":""work-capabilities"",""framework_contract"":""framework-work-v1"","
         & """noninteractive"":true,""idempotent_operations"":true,""operation_lookup"":true,"
         & """workspace_isolation"":true,""semantic_conflict_resolution"":false,"
         & """commands"":[""inspect"",""execute"",""status"",""cancel"",""recover"",""integrate"""
         & (if Mode = "missing-command" then "" else ",""recover-qualified""") & "]"
         & (if Mode = "legacy-only" then "" else ",""qualified_recovery_contract"":"""
              & (if Mode = "bad-contract" then "qualified-recovery-v2" else "qualified-recovery-v1") & '"') & '}');
      return;
   end if;
   pragma Assert (Ada.Command_Line.Argument (2) = "recover-qualified");
   pragma Assert (Ada.Command_Line.Argument_Count = 10);
   declare
      Value : R.Binding;
      Result : Quality_Manager.Results.Operation_Result;
      Claim_Path : constant String := Ada.Command_Line.Argument (8);
   begin
      R.Decode_Request (Read ("expected.json"), Value, Result);
      pragma Assert (Result.Kind = Quality_Manager.Results.Success);
      pragma Assert (Ada.Command_Line.Argument (3) = "--project");
      pragma Assert (Ada.Command_Line.Argument (4) = To_String (Value (R.Project_Directory)));
      pragma Assert (Ada.Command_Line.Argument (5) = "--operation-id");
      pragma Assert (Ada.Command_Line.Argument (6) = To_String (Value (R.Execution_Operation)));
      pragma Assert (Ada.Command_Line.Argument (7) = "--recovery-request");
      pragma Assert (Ada.Command_Line.Argument (9) = "--format" and then Ada.Command_Line.Argument (10) = "json");
      pragma Assert (Read (Claim_Path) = R.Encode_Claim (Value));
      Write ("claim-path.txt", Claim_Path);
      if Ada.Directories.Exists ("settled.json") then
         Ada.Text_IO.Put (Read ("settled.json"));
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Integer'Value (Read ("exit-status.txt"))));
         return;
      elsif Ada.Directories.Exists ("database.txt") then
         declare
            Reply : Unbounded_String;
         begin
            Write ("authority-request.json", R.Encode_Request (Value));
            Quality_Manager.Integration_Authority.Run_Recovery
              (Read ("database.txt"), Ada.Directories.Full_Name ("authority-request.json"), Reply, Result);
            if Result.Kind /= Quality_Manager.Results.Success then
               Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Quality_Manager.Results.Message (Result));
               Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (6));
               return;
            end if;
            Write ("settled.json", Read ("outcome.json"));
            Write ("exit-status.txt", (if Mode = "negative" then "6" else "0"));
            Write ("applied.txt", "one explicitly simulated native restoration");
         end;
      end if;
      if Mode = "response-loss" then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (6));
         return;
      end if;
      Ada.Text_IO.Put (Read ("outcome.json"));
      if Mode = "negative" then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (6)); end if;
   end;
end QM_Recovery_Native_Fixture;
