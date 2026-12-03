with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Release_Policy;
with Quality_Manager.Reproducibility;
with Quality_Manager.Results;

--  Explicit integration acceptance suite; run from the quality_manager root after building phase12_native.
procedure Phase12_Native_Tests is
   package P renames Quality_Manager.Integrations.Processes;
   package R renames Quality_Manager.Reproducibility;
   use type AUnit.Status;
   use type Quality_Manager.Results.Result_Kind;
   Root : constant String := Ada.Directories.Current_Directory;
   Catalogue : constant String := Root & "/docs/phase12/task-catalog.json";
   Template : constant String := Root & "/docs/phase12/native-workflow.template";
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with record
      Workspace : Unbounded_String;
   end record;
   overriding procedure Set_Up (Item : in out Fixture);
   overriding procedure Tear_Down (Item : in out Fixture);
   package Caller is new AUnit.Test_Caller (Fixture);

   procedure Write (Path, Value : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Value);
      Ada.Text_IO.Close (File);
   end Write;

   overriding procedure Set_Up (Item : in out Fixture) is
      Result : Quality_Manager.Results.Operation_Result;
   begin
      R.Prepare_Clean_Workspace (Root, 12_002, Item.Workspace, Result, Copy_Source => False);
      Assert (Result.Kind = Quality_Manager.Results.Success, "private test workspace: " &
              Quality_Manager.Results.Message (Result));
      Ada.Directories.Create_Directory (To_String (Item.Workspace) & "/tree");
      Write (To_String (Item.Workspace) & "/tree/authored.txt", "preserve existing authored content");
   end Set_Up;

   overriding procedure Tear_Down (Item : in out Fixture) is
      Result : Quality_Manager.Results.Operation_Result;
   begin
      if Length (Item.Workspace) > 0 then
         R.Remove_Workspace (To_String (Item.Workspace), 12_002, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "owned acceptance workspace cleanup");
      end if;
   end Tear_Down;

   function Run (Item : Fixture; Command, Path : String) return P.Execution_Result is
      Request : P.Request;
      Result : P.Execution_Result;
   begin
      Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
      Request.Working_Directory := To_Unbounded_String (Root);
      Request.Timeout_Seconds := 300;
      Request.Arguments.Append (To_Unbounded_String (Command));
      Request.Arguments.Append (To_Unbounded_String (Path));
      if Command = "register" then
         Request.Arguments.Append (Item.Workspace & "/tree");
         Request.Arguments.Append (To_Unbounded_String (Template));
      end if;
      P.Execute (Request, Result);
      Assert (Result.Started and then not Result.Timed_Out and then not Result.Output_Exceeded,
              "native acceptance process did not complete: " & To_String (Result.Error_Output));
      return Result;
   end Run;

   function Replaced (Value, Before, After : String) return String is
      Position : constant Natural := Ada.Strings.Fixed.Index (Value, Before);
   begin
      Assert (Position > 0, "test mutation must match the source catalogue");
      return Value (Value'First .. Position - 1) & After & Value (Position + Before'Length .. Value'Last);
   end Replaced;

   procedure Replay (Item : in out Fixture) is
      Before : constant String := Quality_Manager.Release_Policy.Read_Regular_File
        (To_String (Item.Workspace) & "/tree/authored.txt");
      First : constant P.Execution_Result := Run (Item, "register", Catalogue);
      Again : constant P.Execution_Result := Run (Item, "register", Catalogue);
   begin
      Assert (First.Exit_Status = 0, "native registration: " & To_String (First.Error_Output));
      Assert (Again.Exit_Status = 0, "native replay: " & To_String (Again.Error_Output));
      Assert (First.Standard_Output = Again.Standard_Output, "replay must preserve every native task identity");
      Assert (Ada.Strings.Fixed.Count (To_String (Again.Standard_Output), "=TASK-") = 94,
              "all 94 native task mappings must be exported");
      Assert (Quality_Manager.Release_Policy.Read_Regular_File
                (To_String (Item.Workspace) & "/tree/authored.txt") = Before,
              "workflow initialization must preserve authored files");
   end Replay;

   procedure Invalid_Catalogues (Item : in out Fixture) is
      Original : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Catalogue);
      Path : constant String := To_String (Item.Workspace) & "/invalid.json";
      procedure Reject (Text : String) is
      begin
         Write (Path, Text);
         declare
            Result : constant P.Execution_Result := Run (Item, "register", Path);
         begin
            Assert (Result.Exit_Status /= 0, "invalid catalogue must fail");
            Assert (not Ada.Directories.Exists (To_String (Item.Workspace) & "/tree/.model_runner"),
                    "invalid input must not initialize native state");
         end;
      end Reject;
   begin
      Reject (Replaced (Original, """schema_version"": 1", """schema_version"": 2"));
      Reject (Replaced (Original, """threshold_approval"": ""pending""", """threshold_approval"": ""approved"""));
      Reject (Replaced (Original, """id"": ""TASK-1200-01""", """id"": ""TASK-1200-02"""));
      Reject (Replaced (Original, """goal"": ""Freeze repository revisions""", """goal"": """""));
      Reject (Replaced (Original, """dependencies"": []", """dependencies"": [""TASK-1200-02""]"));
      Reject (Replaced (Original, """path"": ""src/quality_manager-model.ads""", """path"": ""../escape"""));
   end Invalid_Catalogues;

   procedure Conflict (Item : in out Fixture) is
      First : constant P.Execution_Result := Run (Item, "register", Catalogue);
      Original : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Catalogue);
      Path : constant String := To_String (Item.Workspace) & "/conflict.json";
   begin
      Assert (First.Exit_Status = 0, "register before conflict: " & To_String (First.Error_Output));
      Write (Path, Replaced (Original, "Freeze repository revisions", "Replace an already registered objective"));
      declare
         Changed : constant P.Execution_Result := Run (Item, "register", Path);
         Again : constant P.Execution_Result := Run (Item, "register", Catalogue);
      begin
         Assert (Changed.Exit_Status /= 0 and then
                 Ada.Strings.Fixed.Index (To_String (Changed.Error_Output), "task conflict") > 0,
                 "changed objective must report a native definition conflict");
         Assert (Again.Exit_Status = 0 and then First.Standard_Output = Again.Standard_Output,
                 "a rejected definition must preserve the registered programme");
      end;
   end Conflict;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (Caller.Create ("native programme registration and replay", Replay'Access));
      Result.Add_Test (Caller.Create ("native catalogue validation before state creation", Invalid_Catalogues'Access));
      Result.Add_Test (Caller.Create ("native registration rejects conflicting definitions", Conflict'Access));
      return Result;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Execute (Reporter) = AUnit.Failure then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Phase12_Native_Tests;
