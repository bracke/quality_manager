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
   Producer_Only : constant Boolean := Ada.Command_Line.Argument_Count = 1
     and then Ada.Command_Line.Argument (1) = "--producer-preconditions";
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
      declare
         Request : P.Request;
         Refused : P.Execution_Result;
      begin
         Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
         Request.Working_Directory := To_Unbounded_String (Root);
         Request.Timeout_Seconds := 300;
         Request.Arguments := [To_Unbounded_String ("verify"), To_Unbounded_String (Catalogue),
                               Item.Workspace & "/tree", To_Unbounded_String (Template),
                               To_Unbounded_String ("TASK-1200-03")];
         P.Execute (Request, Refused);
         Assert (Refused.Started and then not Refused.Timed_Out and then Refused.Exit_Status /= 0
                 and then Ada.Strings.Fixed.Index (To_String (Refused.Error_Output),
                   "baseline audit verification must retain its seven gates") > 0,
                 "an unprepared baseline task was allowed to certify implementation");
         Assert (Quality_Manager.Release_Policy.Read_Regular_File
                   (To_String (Item.Workspace) & "/tree/authored.txt") = Before,
                 "refused baseline completion modified authored source");
      end;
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
      Reject (Replaced (Original, """threshold_approval"": ""approved""", """threshold_approval"": ""pending"""));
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

   procedure Producer_Preconditions (Item : in out Fixture) is
      Parent : constant String := To_String (Item.Workspace) & "/model_runner";
      Absent : constant String := [1 .. 40 => '0'];

      function Producer
        (Project, Revision : String; Command : String := "verify-producer") return P.Execution_Result is
         Request : P.Request;
         Result : P.Execution_Result;
      begin
         Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
         Request.Working_Directory := To_Unbounded_String (Root);
         Request.Timeout_Seconds := 30;
         Request.Arguments.Append (To_Unbounded_String (Command));
         Request.Arguments.Append (To_Unbounded_String (Project));
         if Command /= "prepare-producer" then
            Request.Arguments.Append (To_Unbounded_String (Revision));
         end if;
         P.Execute (Request, Result);
         Assert (Result.Started and then not Result.Timed_Out and then not Result.Output_Exceeded,
                 "producer precondition check did not stop safely");
         return Result;
      end Producer;

      function Git (Words : P.String_Vectors.Vector) return P.Execution_Result is
         Request : P.Request;
         Result : P.Execution_Result;
      begin
         Request.Executable := To_Unbounded_String ("git");
         Request.Working_Directory := To_Unbounded_String (Parent);
         Request.Timeout_Seconds := 30;
         Request.Arguments := Words;
         P.Execute (Request, Result);
         Assert (Result.Started and then not Result.Timed_Out and then Result.Exit_Status = 0,
                 "prepare clean producer fixture: " & To_String (Result.Error_Output));
         return Result;
      end Git;

      procedure Refused (Project, Revision, Reason : String) is
         Result : constant P.Execution_Result := Producer (Project, Revision);
      begin
         Assert (Result.Exit_Status /= 0
                 and then Ada.Strings.Fixed.Index (To_String (Result.Error_Output), Reason) > 0,
                 "producer precondition was not enforced: " & To_String (Result.Error_Output));
         Assert (not Ada.Directories.Exists (Project & "/.model_runner"),
                 "failed producer precondition initialized native state");
      end Refused;

      procedure Reference_Refused (Value, Reason : String) is
         Path : constant String := To_String (Item.Workspace) & "/producer.json";
      begin
         Write (Path, Value);
         declare
            Result : constant P.Execution_Result := Producer (Parent, Path, "resolve-producer");
         begin
            Assert (Result.Exit_Status /= 0
                    and then Ada.Strings.Fixed.Index (To_String (Result.Error_Output), Reason) > 0,
                    "producer reference was not rejected: " & To_String (Result.Error_Output));
            Assert (not Ada.Directories.Exists (Parent & "/.model_runner"),
                    "rejected producer reference initialized native state");
         end;
      end Reference_Refused;

      function Reference (Revision : String) return String is
        ("{""schema_version"":1,""kind"":""phase12-producer-verification"","
         & """repository"":""model_runner"",""profile"":""phase12_baseline"","
         & """commit"":""" & Revision & """,""verification_id"":""VER-000001""}");
   begin
      Refused (To_String (Item.Workspace) & "/tree", "not-a-commit", "exact lowercase Git commit");
      Refused (To_String (Item.Workspace) & "/tree", Absent, "supported producer check contract");
      Ada.Directories.Create_Directory (Parent);
      Write (Parent & "/authored.txt", "producer source stays unchanged");
      declare
         Initialized : constant P.Execution_Result := Git ([To_Unbounded_String ("init"),
                                                            To_Unbounded_String ("-q")]);
         Added : constant P.Execution_Result := Git ([To_Unbounded_String ("add"),
                                                      To_Unbounded_String ("authored.txt")]);
         Committed : constant P.Execution_Result := Git
           ([To_Unbounded_String ("-c"), To_Unbounded_String ("user.name=Phase12 Test"),
             To_Unbounded_String ("-c"), To_Unbounded_String ("user.email=phase12@example.invalid"),
             To_Unbounded_String ("commit"), To_Unbounded_String ("-qm"), To_Unbounded_String ("fixture")]);
         Head : constant P.Execution_Result := Git ([To_Unbounded_String ("rev-parse"),
                                                     To_Unbounded_String ("HEAD")]);
         pragma Unreferenced (Initialized, Added, Committed);
         Revision : constant String := To_String (Head.Standard_Output);
         Before : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Parent & "/authored.txt");
      begin
         Refused (Parent, Absent, "requested binding");
         Assert (Revision'Length >= 40, "fixture commit is not available");
         Refused (Parent, Revision (Revision'First .. Revision'First + 39), "not initialized");
         Assert (Quality_Manager.Release_Policy.Read_Regular_File (Parent & "/authored.txt") = Before,
                 "producer preflight changed existing source");
         Reference_Refused ("{", "not strict JSON");
         Reference_Refused (Replaced (Reference (Absent), """schema_version"":1", """schema_version"":2"),
                            "unsupported producer reference schema");
         Reference_Refused (Replaced (Reference (Absent), "{", "{""passed"":true,"), "six schema-1 fields");
         Reference_Refused (Replaced (Reference (Absent), "VER-000001", "VER-1"), "native verification record");
         Reference_Refused (Reference (Absent), "requested binding");
         Reference_Refused (Reference (Revision (Revision'First .. Revision'First + 39)), "not initialized");
         declare
            Prepared : constant P.Execution_Result := Producer (Parent, "", "prepare-producer");
         begin
            Assert (Prepared.Exit_Status /= 0
                    and then Ada.Strings.Fixed.Index (To_String (Prepared.Error_Output), "already be ignored") > 0,
                    "scope preparation accepted a directory without an existing ignore rule");
         end;
         Write (Parent & "/authored.txt", "uncommitted producer change");
         declare
            Dirty : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Parent & "/authored.txt");
         begin
            Refused (Parent, Revision (Revision'First .. Revision'First + 39), "must remain clean");
            Assert (Quality_Manager.Release_Policy.Read_Regular_File (Parent & "/authored.txt") = Dirty,
                    "producer preflight overwrote uncommitted source");
         end;
         Assert (Before'Length > 0 and then Before (Before'Last) = ASCII.LF,
                 "owned one-line fixture has no final newline");
         Write (Parent & "/authored.txt", Before (Before'First .. Before'Last - 1));
         Assert (Quality_Manager.Release_Policy.Read_Regular_File (Parent & "/authored.txt") = Before,
                 "owned fixture restoration changed its bytes");
         Write (Parent & "/.gitignore", ".phase12-cli-full-current/" & ASCII.LF);
         Ada.Directories.Create_Directory (Parent & "/.phase12-cli-full-current");
         Write (Parent & "/.phase12-cli-full-current/tracked.txt", "tracked input must not be excluded");
         declare
            Added : constant P.Execution_Result := Git
              ([To_Unbounded_String ("add"), To_Unbounded_String ("-f"),
                To_Unbounded_String (".gitignore"), To_Unbounded_String (".phase12-cli-full-current/tracked.txt")]);
            Committed : constant P.Execution_Result := Git
              ([To_Unbounded_String ("-c"), To_Unbounded_String ("user.name=Phase12 Test"),
                To_Unbounded_String ("-c"), To_Unbounded_String ("user.email=phase12@example.invalid"),
                To_Unbounded_String ("commit"), To_Unbounded_String ("-qm"),
                To_Unbounded_String ("tracked ignored fixture")]);
            Prepared : constant P.Execution_Result := Producer (Parent, "", "prepare-producer");
            pragma Unreferenced (Added, Committed);
         begin
            Assert (Prepared.Exit_Status /= 0
                    and then Ada.Strings.Fixed.Index (To_String (Prepared.Error_Output), "tracked input") > 0,
                    "scope preparation accepted a tracked input: " & To_String (Prepared.Error_Output));
            Assert (not Ada.Directories.Exists (Parent & "/.model_runner"),
                    "rejected scope preparation initialized native state");
         end;
      end;
   end Producer_Preconditions;

   procedure Baseline_Envelope (Item : in out Fixture) is
      Revision : constant String := [1 .. 40 => 'a'];
      Path : constant String := To_String (Item.Workspace) & "/baseline.json";
      Original : constant String :=
        "{""schema_version"":1,""kind"":""phase12-baseline-proof"",""producers"":{"
        & """quality_manager"":""" & Revision & """,""ada_quality"":""" & Revision
        & """,""ada_quality_summary"":""" & Revision & """,""improve"":""" & Revision
        & """,""model_runner"":""" & Revision & """},""model_runner_verification"":{"
        & """schema_version"":1,""kind"":""phase12-producer-verification"","
        & """repository"":""model_runner"",""profile"":""phase12_baseline"","
        & """commit"":""" & Revision & """,""verification_id"":""VER-000001""}}";

      procedure Refused (Value : String) is
      begin
         Write (Path, Value);
         declare
            Result : constant P.Execution_Result := Run (Item, "check-baseline-format", Path);
         begin
            Assert (Result.Exit_Status /= 0, "invalid baseline envelope was accepted");
            Assert (not Ada.Directories.Exists (To_String (Item.Workspace) & "/tree/.model_runner"),
                    "baseline format validation created native state");
         end;
      end Refused;

      procedure Coverage_Envelopes is
         Coverage_Path : constant String := To_String (Item.Workspace) & "/coverage.txt";
         Summary : constant String := "covered=9" & ASCII.LF & "total=10" & ASCII.LF
           & "complete=true" & ASCII.LF & "inventory=gcov-production-lines-v3" & ASCII.LF
           & "source_fingerprint=source" & ASCII.LF & "toolchain_fingerprint=toolchain" & ASCII.LF;

         function Check_Coverage (Text : String) return P.Execution_Result is
            Request : P.Request;
            Result : P.Execution_Result;
         begin
            Write (Coverage_Path, Text);
            Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
            Request.Working_Directory := To_Unbounded_String (Root);
            Request.Timeout_Seconds := 30;
            Request.Arguments := [To_Unbounded_String ("check-coverage-format"),
                                  To_Unbounded_String (Coverage_Path), To_Unbounded_String ("source"),
                                  To_Unbounded_String ("toolchain")];
            P.Execute (Request, Result);
            Assert (Result.Started and then not Result.Timed_Out, "coverage envelope check did not finish");
            return Result;
         end Check_Coverage;

         procedure Rejected (Text : String) is
            Result : constant P.Execution_Result := Check_Coverage (Text);
         begin
            Assert (Result.Exit_Status /= 0, "invalid coverage evidence was accepted: " & Text);
         end Rejected;
      begin
         declare
            Result : constant P.Execution_Result := Check_Coverage (Summary);
         begin
            Assert (Result.Exit_Status = 0, "the exact 90-percent boundary must pass");
            Assert (Ada.Strings.Fixed.Index (To_String (Result.Standard_Output),
                    "qualification has not been verified") > 0, "coverage parsing claimed qualification");
         end;
         declare
            Result : constant P.Execution_Result := Check_Coverage
              (Summary & "file_one_covered=9" & ASCII.LF & "file_one_total=10" & ASCII.LF);
         begin
            Assert (Result.Exit_Status = 0, "standard per-file evidence must remain supported");
         end;
         Rejected (Replaced (Summary, "covered=9", "covered=8"));
         Rejected (Replaced (Summary, "covered=9", "covered=11"));
         Rejected (Replaced (Summary, "total=10", "total=0"));
         Rejected (Replaced (Summary, "covered=9", "covered=+9"));
         Rejected (Replaced (Summary, "covered=9", "covered=9999999999"));
         Rejected (Replaced (Summary, "complete=true", "complete=false"));
         Rejected (Replaced (Summary, "complete=true" & ASCII.LF, ""));
         Rejected (Replaced (Summary, "lines-v3", "lines-v4"));
         Rejected (Replaced (Summary, "fingerprint=source", "fingerprint=other"));
         Rejected (Replaced (Summary, "fingerprint=toolchain", "fingerprint=other"));
         Rejected (Summary & "covered=9" & ASCII.LF);
         Rejected (Summary & "passed=true" & ASCII.LF);
         Rejected (Summary & "file_one_total=unknown" & ASCII.LF);
         Rejected (Summary & "file_one_covered=9" & ASCII.LF);
         Rejected (Summary & "file_one_covered=11" & ASCII.LF & "file_one_total=10" & ASCII.LF);
         Assert (not Ada.Directories.Exists (To_String (Item.Workspace) & "/tree/.model_runner"),
                 "coverage envelope parsing created native state");
      end Coverage_Envelopes;
   begin
      Coverage_Envelopes;
      Write (Path, Original);
      declare
         Result : constant P.Execution_Result := Run (Item, "check-baseline-format", Path);
      begin
         Assert (Result.Exit_Status = 0, "valid baseline envelope: " & To_String (Result.Error_Output));
         Assert (Ada.Strings.Fixed.Index (To_String (Result.Standard_Output),
                 "producer evidence has not been verified") > 0,
                 "format validation must not claim producer qualification");
      end;
      Refused ("{");
      Refused (Replaced (Original, """schema_version"":1", """schema_version"":2"));
      Refused (Replaced (Original, "{", "{""passed"":true,"));
      Refused (Replaced (Original, "{", "{""schema_version"":1,"));
      Refused (Replaced (Original, """improve""", """unexpected"""));
      Refused (Replaced (Original, """quality_manager"":""" & Revision,
                         """quality_manager"":""" & Revision (1 .. 39)));
      Refused (Replaced (Original, """commit"":""" & Revision,
                         """commit"":""" & [1 .. 40 => 'b']));
      Refused (Replaced (Original, "VER-000001", "VER-1"));
      Refused (Replaced (Original, "phase12_baseline", "other_profile"));
      Refused (Original & [1 .. 16_384 => ' ']);
      declare
         Request : P.Request;
         Result : P.Execution_Result;
      begin
         Write (Path, Original);
         Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
         Request.Working_Directory := To_Unbounded_String (Root);
         Request.Timeout_Seconds := 30;
         Request.Arguments := [To_Unbounded_String ("check-baseline-bindings"), Item.Workspace,
                               To_Unbounded_String (Path)];
         P.Execute (Request, Result);
         Assert (Result.Started and then not Result.Timed_Out and then Result.Exit_Status /= 0
                 and then Ada.Strings.Fixed.Index (To_String (Result.Error_Output),
                   "missing baseline producer: quality_manager") > 0,
                 "missing producer must not resolve: " & To_String (Result.Error_Output));
         Assert (not Ada.Directories.Exists (To_String (Item.Workspace) & "/quality_manager"),
                 "binding validation created a producer checkout");
         Request.Arguments (1) := To_Unbounded_String ("check-baseline-evidence");
         P.Execute (Request, Result);
         Assert (Result.Started and then not Result.Timed_Out and then Result.Exit_Status /= 0
                 and then Ada.Strings.Fixed.Index (To_String (Result.Error_Output),
                   "baseline evidence requires the committed proof location") > 0,
                 "receipt verification accepted a caller-selected proof: " & To_String (Result.Error_Output));
         Assert (not Ada.Directories.Exists (To_String (Item.Workspace) & "/tree/.model_runner"),
                 "refused receipt verification created workflow state");
         Request.Working_Directory := Item.Workspace & "/tree";
         Request.Arguments := [To_Unbounded_String ("verify-baseline"), Request.Working_Directory,
                               Item.Workspace];
         P.Execute (Request, Result);
         Assert (Result.Started and then not Result.Timed_Out and then Result.Exit_Status /= 0
                 and then Ada.Strings.Fixed.Index (To_String (Result.Error_Output),
                   "baseline programme is not initialized") > 0,
                 "baseline verification silently initialized a programme: " & To_String (Result.Error_Output));
         Assert (not Ada.Directories.Exists (To_String (Item.Workspace) & "/tree/.model_runner"),
                 "baseline verification initialized an unregistered programme");
      end;
   end Baseline_Envelope;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      if not Producer_Only then
         Result.Add_Test (Caller.Create ("native programme registration and replay", Replay'Access));
         Result.Add_Test (Caller.Create
           ("native catalogue validation before state creation", Invalid_Catalogues'Access));
         Result.Add_Test (Caller.Create ("native registration rejects conflicting definitions", Conflict'Access));
      end if;
      Result.Add_Test (Caller.Create ("producer checks reject wrong identities before state changes",
                                     Producer_Preconditions'Access));
      Result.Add_Test (Caller.Create ("baseline envelopes bind producers without certifying them",
                                     Baseline_Envelope'Access));
      return Result;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Ada.Command_Line.Argument_Count /= 0 and then not Producer_Only then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "usage: phase12_native_tests [--producer-preconditions]");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   if Execute (Reporter) = AUnit.Failure then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Phase12_Native_Tests;
