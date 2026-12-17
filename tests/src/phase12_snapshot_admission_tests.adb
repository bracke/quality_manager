with Ada.Command_Line;
with Ada.Containers;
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
with Model_Runner.Errors;
with Model_Runner.Framework;
with Model_Runner.Framework.Configurations;
with Model_Runner.Framework.Records;
with Model_Runner.Framework.Stores;
with Model_Runner.Framework.Tasks;
with Model_Runner.Framework.Transitions;
with Model_Runner.Framework.Work;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Release_Policy;

--  Operator admission on isolated copies: producer evidence cannot replace prerequisite or native work gates.
procedure Phase12_Snapshot_Admission_Tests is
   package F renames Model_Runner.Framework;
   package P renames Quality_Manager.Integrations.Processes;
   Root : constant String := Ada.Directories.Current_Directory;
   Project : constant String := Ada.Command_Line.Argument (2);
   Negative : constant String := Ada.Directories.Containing_Directory
     (Ada.Directories.Containing_Directory (Project)) & "/negative/quality_manager";
   Kind : constant String := "phase12_snapshot_audit";
   Audit : constant String := "docs/phase12/native-snapshot-audit.md";
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Fixture);
   use type AUnit.Status;
   use type Ada.Containers.Count_Type;
   use type F.Area;
   Store : F.Stores.Store;
   Status : Model_Runner.Errors.Error_Info;

   procedure Must (Detail : String) is
   begin
      Assert (Model_Runner.Errors.Is_Ok (Status), Detail);
   end Must;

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

   function Find (Id : String) return String is
      Value : F.Records.Item;
      Selected : Unbounded_String;
   begin
      for Name of F.Tasks.List (Store) loop
         F.Tasks.Definition (Store, Name, Value, Status);
         Must ("read programme identity");
         if F.Records.Get (Value, "field.phase12_id") = Id
           and then F.Tasks.State_Of (Store, Name) not in "rejected" | "cancelled"
         then
            Assert (Length (Selected) = 0, "programme identity must be unique");
            Selected := To_Unbounded_String (Name);
         end if;
      end loop;
      Assert (Length (Selected) > 0, "programme identity is absent: " & Id);
      return To_String (Selected);
   end Find;

   function Snapshot (Path : String; Only_Tasks : Boolean := False; Except_Task : String := "") return String is
      Value : F.Records.Item;
      Text : Unbounded_String;
   begin
      F.Stores.Open_To_Read (Store, Path, Status);
      Must ("open exact native refusal snapshot");
      for Area in F.Area loop
         if not Only_Tasks or else Area = F.Tasks_Area then
            for Name of F.Stores.Names (Store, Area) loop
               if Except_Task = "" or else Ada.Strings.Fixed.Index (Name, Except_Task) /= 1 then
                  F.Stores.Read (Store, Area, Name, Value, Status);
                  Must ("read exact native snapshot record: " & Name);
                  Append (Text, Area'Image & ":" & Name & ":" & GNAT.SHA256.Digest (F.Records.Serialize (Value)));
               end if;
            end loop;
         end if;
      end loop;
      F.Stores.Close (Store);
      return To_String (Text);
   end Snapshot;

   function Command (Path, Verb : String) return P.Execution_Result is
      Request : P.Request;
      Outcome : P.Execution_Result;
   begin
      Request.Executable := To_Unbounded_String (Root & "/tools/bin/phase12_native");
      Request.Working_Directory := To_Unbounded_String (Path);
      Request.Timeout_Seconds := 600;
      Request.Environment.Append (To_Unbounded_String ("PATH=" & Ada.Environment_Variables.Value ("PATH")));
      Request.Environment.Append (To_Unbounded_String ("HOME=" & Ada.Environment_Variables.Value ("HOME")));
      Request.Arguments :=
        [To_Unbounded_String (Verb), To_Unbounded_String (Path & "/docs/phase12/task-catalog.json"),
         To_Unbounded_String (Path), To_Unbounded_String (Path & "/docs/phase12/native-workflow.template")];
      if Verb = "verify" then
         Request.Arguments.Append (To_Unbounded_String ("TASK-12B-08"));
      elsif Verb = "prepare-snapshot" then
         Request.Arguments.Append (To_Unbounded_String (Path & "/docs/phase12/native-snapshot-proof.json"));
         Request.Arguments.Append (To_Unbounded_String (Ada.Command_Line.Argument (3)));
      end if;
      P.Execute (Request, Outcome);
      Assert (Outcome.Started and then not Outcome.Timed_Out and then not Outcome.Output_Exceeded,
              "bounded snapshot admission command did not finish");
      return Outcome;
   end Command;

   procedure Refuse (Path, Verb, Reason : String) is
      Before : constant String := Snapshot (Path);
      Outcome : constant P.Execution_Result := Command (Path, Verb);
   begin
      Assert (Outcome.Exit_Status /= 0, "unsupported snapshot authority was granted: " & Verb);
      Assert (Ada.Strings.Fixed.Index (To_String (Outcome.Error_Output), Reason) > 0,
              "unexpected refusal for " & Verb & ": " & To_String (Outcome.Error_Output));
      Assert (Snapshot (Path) = Before, "refused snapshot request modified native state");
   end Refuse;

   procedure Snapshot_Admission (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Definition, Runtime, Settings : F.Records.Item;
      Selected : Unbounded_String;
      Index : constant String := Project & "/docs/phase12/native-snapshot-proof.json";
      Original : constant String := Read (Index);
      Proof : constant String := Read (Project & "/docs/phase12/production-config-proof.json");
      Recovery : F.Stores.Recovery_Report;
      Change : F.Stores.Transaction;
   begin
      F.Stores.Open_To_Read (Store, Project, Status);
      Must ("open completed prerequisite fixture");
      Selected := To_Unbounded_String (Find ("TASK-12B-08"));
      F.Tasks.Definition (Store, To_String (Selected), Definition, Status);
      Must ("read unprepared snapshot task");
      for Dependency of F.Lines_Of (F.Records.Get (Definition, "depends_on")) loop
         Assert (F.Tasks.State_Of (Store, Dependency) = "complete",
                 "the actual native A16 prerequisite is complete");
      end loop;
      Assert (F.Lines_Of (F.Records.Get (Definition, "depends_on")).Length = 1,
              "snapshot task must retain the completed A16 prerequisite");
      F.Stores.Read (Store, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read initial snapshot generation");
      Assert (F.Records.Get (Runtime, "generation") = "0", "fixture snapshot work was not previously executed");
      F.Stores.Close (Store);
      Refuse (Project, "verify", "registration verification cannot certify the snapshot audit");
      Refuse (Project, "verify-snapshot", "snapshot audit has not been admitted");
      Write (Index, "{}");
      Refuse (Project, "prepare-snapshot", "B08 proof substitution");
      Write (Index, Original);
      Write (Project & "/" & Audit, "Existing developer document");
      Refuse (Project, "prepare-snapshot", "snapshot audit document already exists");
      Assert (Read (Project & "/" & Audit) = "Existing developer document", "existing audit changed");
      Ada.Directories.Delete_File (Project & "/" & Audit);

      --  Explicitly simulated missing-prerequisite fixture. Reopen through the public API; retain all history.
      --  This copy is never completed again or used for model work or programme credit.
      F.Stores.Open (Store, Negative, Recovery, Status);
      Must ("open isolated negative prerequisite fixture");
      declare
         Dependency : constant String := Find ("TASK-12A-16");
      begin
         Change := F.Stores.No_Changes;
         F.Tasks.Move
           (Store, Change, Dependency, "accepted", "simulated missing prerequisite for isolated admission coverage",
            Granted => [F.Transitions.Ordinary => True, F.Transitions.Reopen => True, others => False],
            Status => Status, Actor => "user");
         Must ("simulate missing prerequisite through supported reopen");
         F.Stores.Commit (Store, Change, Status);
         Must ("commit isolated missing-prerequisite simulation");
      end;
      F.Stores.Close (Store);
      Refuse (Negative, "prepare-snapshot", "snapshot audit waits for an incomplete native A16 audit");
      declare
         Other_Tasks : constant String := Snapshot (Project, Only_Tasks => True, Except_Task => To_String (Selected));
         Outcome : constant P.Execution_Result := Command (Project, "prepare-snapshot");
      begin
         Assert (Outcome.Exit_Status = 0, "qualified snapshot audit could not receive bounded authority: "
                 & To_String (Outcome.Error_Output));
         Assert (Snapshot (Project, Only_Tasks => True, Except_Task => To_String (Selected)) = Other_Tasks,
                 "snapshot admission changed existing component histories");
      end;
      F.Stores.Open_To_Read (Store, Project, Status);
      Must ("read bounded snapshot admission");
      F.Tasks.Definition (Store, To_String (Selected), Definition, Status);
      Must ("read bounded snapshot definition");
      F.Configurations.Read (Store, Settings, Status);
      Must ("read bounded snapshot authority");
      F.Stores.Read (Store, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read retained unexecuted snapshot generation");
      Assert (F.Records.Get (Runtime, "generation") = "0"
              and then F.Records.Get (Definition, "kind") = Kind
              and then F.Tasks.State_Of (Store, To_String (Selected)) = "accepted"
              and then F.Tasks.Ready (Store, To_String (Selected)).Ready,
              "bounded snapshot admission did not satisfy native readiness without executing work");
      Assert (F.Tasks.Gate_Names (Store, Kind).Length = 7
              and then F.Work.Time_Allowed (Store, To_String (Selected)) = 1_200,
              "snapshot admission changed the seven gates or execution cap");
      Assert (F.Records.Get (Settings, "map.permission.kind." & Kind & ".write_source") = "roots=" & Audit
              and then F.Records.Get (Settings, "map.permission.kind.phase12_program.write_source") = "off"
              and then F.Records.Get (Settings, "map.permission.kind." & Kind & ".request_integration") = "off"
              and then F.Records.Get (Settings, "map.permission.kind." & Kind & ".use_network") = "off",
              "snapshot admission widened source, integration or network authority");
      F.Stores.Close (Store);
      Refuse (Project, "verify", "registration verification cannot certify the snapshot audit");
      Refuse (Project, "verify-snapshot", "snapshot completion requires successful captured native work");
      Write (Project & "/" & Audit, "A document alone is not captured native work.");
      Refuse (Project, "verify-snapshot", "snapshot completion requires successful captured native work");
      Ada.Directories.Delete_File (Project & "/" & Audit);
      Assert (not Ada.Directories.Exists (Project & "/" & Audit), "admission manufactured an audit document");
      Assert (Read (Index) = Original
              and then Read (Project & "/docs/phase12/production-config-proof.json") = Proof,
              "snapshot admission changed its protected evidence");
   end Snapshot_Admission;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (Caller.Create ("snapshot admission retains prerequisites, evidence and work capture",
                                     Snapshot_Admission'Access));
      return Result;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Ada.Command_Line.Argument_Count /= 3 or else Ada.Command_Line.Argument (1) /= "--qualified-fixture" then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   if Execute (Reporter) = AUnit.Failure then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure); end if;
end Phase12_Snapshot_Admission_Tests;
