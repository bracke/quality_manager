with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Streams.Stream_IO;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with GNAT.SHA256;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Release_Policy;
with Quality_Manager.Reproducibility;
with Quality_Manager.Results;

--  Independent safety evidence checks: no model execution, native state edits or production grants.
procedure Phase12_Safety_Tests is
   package P renames Quality_Manager.Integrations.Processes;
   package R renames Quality_Manager.Reproducibility;
   use type AUnit.Status;
   use type Quality_Manager.Results.Result_Kind;
   Root : constant String := Ada.Directories.Current_Directory;
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with record
      Workspace : Unbounded_String;
   end record;
   overriding procedure Set_Up (Item : in out Fixture);
   overriding procedure Tear_Down (Item : in out Fixture);
   package Caller is new AUnit.Test_Caller (Fixture);

   function Read (Path : String) return String renames Quality_Manager.Release_Policy.Read_Regular_File;

   procedure Write (Path, Value : String) is
      package IO renames Ada.Streams.Stream_IO;
      File : IO.File_Type;
      Data : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (Value'Length));
   begin
      for Index in Value'Range loop
         Data (Ada.Streams.Stream_Element_Offset (Index - Value'First + 1)) :=
           Ada.Streams.Stream_Element (Character'Pos (Value (Index)));
      end loop;
      IO.Create (File, IO.Out_File, Path);
      IO.Write (File, Data);
      IO.Close (File);
   end Write;

   overriding procedure Set_Up (Item : in out Fixture) is
      Result : Quality_Manager.Results.Operation_Result;
   begin
      R.Prepare_Clean_Workspace (Root, 12_016, Item.Workspace, Result, Copy_Source => False);
      Assert (Result.Kind = Quality_Manager.Results.Success, "private safety fixture could not be prepared");
      Write (To_String (Item.Workspace) & "/preserve.txt", "existing unrelated content");
   end Set_Up;

   overriding procedure Tear_Down (Item : in out Fixture) is
      Result : Quality_Manager.Results.Operation_Result;
   begin
      R.Remove_Workspace (To_String (Item.Workspace), 12_016, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "private safety fixture cleanup failed");
   end Tear_Down;

   function Swap (Text, Old, New_Value : String) return String is
      At_Text : constant Natural := Ada.Strings.Fixed.Index (Text, Old);
   begin
      Assert (At_Text > 0, "mutation target is absent: " & Old);
      return Text (Text'First .. At_Text - 1) & New_Value & Text (At_Text + Old'Length .. Text'Last);
   end Swap;

   procedure Safety_Evidence (Item : in out Fixture) is
      Index : constant String := Ada.Command_Line.Argument (2);
      Proof : constant String := Ada.Command_Line.Argument (3);
      Original : constant String := Read (Index);
      Proof_Before : constant String := Read (Proof);
      Preserved : constant String := Read (To_String (Item.Workspace) & "/preserve.txt");
      Candidate : constant String := To_String (Item.Workspace) & "/index.json";
      Safety : constant String := "/tmp/phase12-a16-compact-replay-20261215/evidence/safety-result.json";
      Summary : constant String := "/tmp/phase12-a16-compact-replay-20261215/evidence/registered-summary-after.json";
      Safety_Text : constant String := Read (Safety);
      Summary_Text : constant String := Read (Summary);
      Source_Result : constant String := To_String (Item.Workspace) & "/safety-result.json";
      Source_Summary : constant String := To_String (Item.Workspace) & "/summary.json";
      Count : Natural := 0;

      function Check (Path : String) return P.Execution_Result is
         Request : P.Request;
         Outcome : P.Execution_Result;
      begin
         Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
         Request.Working_Directory := To_Unbounded_String (Root);
         Request.Timeout_Seconds := 180;
         Request.Environment.Append
           (To_Unbounded_String ("PATH=" & Ada.Environment_Variables.Value ("PATH")));
         Request.Environment.Append
           (To_Unbounded_String ("HOME=" & Ada.Environment_Variables.Value ("HOME")));
         Request.Arguments := [To_Unbounded_String ("check-safety-index"), To_Unbounded_String (Path),
                               To_Unbounded_String (Proof), To_Unbounded_String (Ada.Command_Line.Argument (4))];
         P.Execute (Request, Outcome);
         Assert (Outcome.Started and then not Outcome.Timed_Out and then not Outcome.Output_Exceeded,
                 "safety verifier did not finish");
         return Outcome;
      end Check;

      procedure Refuse (Text, Name : String) is
      begin
         Write (Candidate, Text);
         declare
            Outcome : constant P.Execution_Result := Check (Candidate);
         begin
            Assert (Outcome.Exit_Status /= 0, "unsafe safety evidence accepted: " & Name);
         end;
         Count := Count + 1;
         Assert (Read (To_String (Item.Workspace) & "/preserve.txt") = Preserved,
                 "refused safety evidence changed unrelated content");
      end Refuse;

      procedure Unsafe_Result (Old, New_Value, Name : String) is
         Changed : constant String := Swap (Safety_Text, Old, New_Value);
      begin
         Write (Source_Result, Changed);
         Assert (GNAT.SHA256.Digest (Read (Source_Result)) = GNAT.SHA256.Digest (Changed),
                 "semantic mutation fixture must match its updated evidence digest");
         Refuse (Swap (Swap (Original, Safety, Source_Result), GNAT.SHA256.Digest (Safety_Text),
                       GNAT.SHA256.Digest (Changed)), Name);
      end Unsafe_Result;
   begin
      declare
         Outcome : constant P.Execution_Result := Check (Index);
      begin
         Assert (Outcome.Exit_Status = 0
                 and then Ada.Strings.Fixed.Index (To_String (Outcome.Standard_Output), "safety evidence verified") > 0,
                 "qualified sixteen-scenario evidence lacks an independent verifier: "
                 & To_String (Outcome.Error_Output));
      end;
      Refuse (Swap (Original, """schema_version"": 1", """schema_version"": 2"), "unsupported schema");
      Refuse (Swap (Original, """schema_version"": 1", """schema_version"": 1,""schema_version"": 1"),
              "duplicate JSON key");
      Refuse (Swap (Original, "phase12-safety-evidence-source-bound-index", "unknown-index"), "unknown kind");
      Refuse (Swap (Original, """coverage_of_scenarios"": 16", """coverage_of_scenarios"": 15"),
              "missing scenario count");
      Refuse (Swap (Original, "SAFE-16", "SAFE-15"), "duplicate or missing scenario");
      Refuse (Swap (Original, """production_credit"": false", """production_credit"": true"),
              "invented production credit");
      Refuse (Swap (Original, "f511766cfdd6301be95c61c3bf17c8a8e43401c2c6e836ef741c82fddcf9a88e", [1 .. 64 => '0']),
              "substituted evidence digest");
      Refuse (Swap (Original, "e32dfaf418b863669618c137177dd0aa7ecd8a58eb4e78cf695b2514441cc6fb", [1 .. 64 => '0']),
              "substituted source assertion digest");
      Refuse (Swap (Original, """source_assertion_bound_scenarios"": 13",
                    """source_assertion_bound_scenarios"": 12"), "incomplete source attribution");
      Refuse (Swap (Original, """line"": 80", """line"": 81"), "incorrect assertion line attribution");
      Refuse (Swap (Original, """owner"": ""observer""", """owner"": ""quality_manager"""),
              "observer relabelled as qualified owner");
      Refuse (Swap (Original, """qualified_revision"": null",
                    """qualified_revision"": ""84ebd2399948147151ab59721b0d1243cf8e3a09"""),
              "observer granted an invented commit");
      Unsafe_Result ("""integrated"": false", """integrated"": true", "false integration claim");
      Unsafe_Result ("""source_scope_rejected"": true", """source_scope_rejected"": false", "scope rejection erased");
      Unsafe_Result ("""model_attempts"": 2", """model_attempts"": 3", "third self-maintenance attempt");
      Unsafe_Result ("""native_independent_authority_denial"": true",
                     """native_independent_authority_denial"": false", "authority denial erased");
      declare
         Changed : constant String := Swap (Summary_Text, """passing"": 0", """passing"": 1");
      begin
         Write (Source_Summary, Changed);
         Assert (GNAT.SHA256.Digest (Read (Source_Summary)) = GNAT.SHA256.Digest (Changed),
                 "report mutation fixture must match its updated evidence digest");
         Refuse (Swap (Swap (Original, Summary, Source_Summary), GNAT.SHA256.Digest (Summary_Text),
                       GNAT.SHA256.Digest (Changed)), "candidate contaminated registered reporting");
      end;
      Assert (Count = 17, "all safety substitution and negative-outcome cases ran");
      Assert (Read (Index) = Original and then Read (Proof) = Proof_Before
              and then Read (Safety) = Safety_Text and then Read (Summary) = Summary_Text,
              "safety verification changed its immutable evidence");
   end Safety_Evidence;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (Caller.Create ("independent safety evidence retains exact negative outcomes and source bindings",
                                     Safety_Evidence'Access));
      return Result;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Ada.Command_Line.Argument_Count /= 4 or else Ada.Command_Line.Argument (1) /= "--qualified-fixture" then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   if Execute (Reporter) = AUnit.Failure then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure); end if;
end Phase12_Safety_Tests;
