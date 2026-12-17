with Quality_Manager.Storage.Portfolio.Downstream;
with Quality_Manager.Storage.Portfolio.Overlays;
with Ada_Quality.Candidate_Sources;
with Quality_Manager.Qualification;
with Quality_Manager.Storage.Portfolio.Algorithms;
with Quality_Manager.Storage.Portfolio;
with Ada.Calendar.Conversions;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Interfaces;
with Quality_Manager.Candidates;
with Quality_Manager.Identities;
with Quality_Manager.Model;
with Quality_Manager.Storage.Schema;
with Quality_Manager.Storage.Records;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with Ada_Quality.Reporting;
with Ada_Quality.Reporting.Snapshots;
with Ada_Quality.Storage;
with Ada_Quality.Storage.Registry;
with Ada_Quality_Summary.Repository.Quiescence;
with GNAT.SHA256;
with Hostkit;
with Hostkit.Process;
with Hostkit.Fs;
with Hostkit.Lease_Files;
with Improve.Storage.Snapshots;
with Model_Runner.Errors;
with Model_Runner.Framework.State_Snapshots;
with Model_Runner.Framework.Stores;
with Project_Tools.Files;
with Project_Tools.Test_Fixtures;
with Quality_Manager.Results;
with QM_Backup_Inventory;
with Quality_Manager.Storage.Snapshots;

--  Synthetic owner contracts; these fixtures provide no model, remediation or production credit.
procedure State_Snapshot_Contract_Tests is
   package C renames Quality_Manager.Storage;
   package CQ renames Quality_Manager.Storage.Snapshots;
   package A renames Ada_Quality.Storage;
   package AQ renames Ada_Quality.Reporting.Snapshots;
   package I renames Improve.Storage;
   package IQ renames Improve.Storage.Snapshots;
   package N renames Model_Runner.Framework.Stores;
   package NQ renames Model_Runner.Framework.State_Snapshots;
   package Q renames Ada_Quality_Summary.Repository.Quiescence;
   package R renames Quality_Manager.Results;
   package E renames Model_Runner.Errors;
   package T renames Project_Tools.Test_Fixtures;
   use type AUnit.Status;
   use type R.Result_Kind;
   use type Ada.Directories.File_Kind;
   type Owner is (Coordinator, Assessment, Improvement, Execution);
   type Texts is array (Owner) of Unbounded_String;
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Fixture);

   function Digest (Root : String) return String is
      Context : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
   begin
      for Path of Project_Tools.Files.List_Tree (Root, "*") loop
         if Ada.Directories.Kind (To_String (Path)) = Ada.Directories.Ordinary_File then
            GNAT.SHA256.Update (Context, To_String (Path));
            GNAT.SHA256.Update (Context, Project_Tools.Files.Read_Raw_File (To_String (Path)));
         end if;
      end loop;
      return GNAT.SHA256.Digest (Context);
   end Digest;

   procedure Create (Root : String; Paths, Identities : out Texts) is
      CS : C.Store;
      AS_Store : A.Store;
      IS_Store : I.Store;
      NS : N.Store;
      View : Ada_Quality.Reporting.Session;
      Status : R.Operation_Result;
      Native_Status : E.Error_Info;
   begin
      Paths := [Coordinator => To_Unbounded_String (Root & "/coordinator.db"),
                Assessment => To_Unbounded_String (Root & "/assessment.db"),
                Improvement => To_Unbounded_String (Root & "/improvement.db"),
                Execution => To_Unbounded_String (Root & "/native")];
      C.Open (CS, To_String (Paths (Coordinator)), True, Status);
      Assert (Status.Kind = R.Success, "coordinator owner fixture failed");
      Identities (Coordinator) := To_Unbounded_String (C.Identity (CS));
      C.Close (CS, Status);
      Assert (Status.Kind = R.Success, "coordinator owner fixture could not close");
      A.Open (AS_Store, To_String (Paths (Assessment)));
      A.Close (AS_Store);
      Ada_Quality.Reporting.Open (View, To_String (Paths (Assessment)));
      Identities (Assessment) := To_Unbounded_String (Ada_Quality.Reporting.Database_Identity (View));
      Ada_Quality.Reporting.Close (View);
      I.Open (IS_Store, To_String (Paths (Improvement)), Writable => True);
      Identities (Improvement) := To_Unbounded_String (I.Identity (IS_Store));
      I.Close (IS_Store);
      Ada.Directories.Create_Directory (To_String (Paths (Execution)));
      N.Create (NS, To_String (Paths (Execution)), "snapshot-contract-fixture", Native_Status);
      Assert (E.Is_Ok (Native_Status), "execution owner fixture failed");
      Identities (Execution) := To_Unbounded_String (N.Project_Id (NS));
      N.Close (NS);
   end Create;

   function Writer (Which : Owner; Path : String) return Integer is
      Args : Hostkit.String_Vectors.Vector;
      Result : Hostkit.Process.Process_Outcome;
   begin
      Args.Append (To_Unbounded_String ("--writer"));
      Args.Append (To_Unbounded_String (Owner'Image (Which)));
      Args.Append (To_Unbounded_String (Path));
      Result := Hostkit.Process.Run_Captured
        (Ada.Directories.Full_Name (Ada.Command_Line.Command_Name), Args, Timeout_Ms => 10_000);
      Assert (Result.Started and then not Result.Timed_Out, "actual separate owner writer must finish");
      return Result.Exit_Status;
   end Writer;

   procedure All_Writers (Paths : Texts; Expected : Integer) is
   begin
      for Which in Owner loop
         Assert (Writer (Which, To_String (Paths (Which))) = Expected,
                 "unexpected separate writer outcome for " & Owner'Image (Which));
      end loop;
   end All_Writers;

   procedure Check_Consistent_Contracts (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Root : constant String := T.Fresh_Temp_Dir ("snapshot-owner-contracts");
      Paths, Identities : Texts;
   begin
      Assert (Positive'Image (CQ.Contract_Version) & Positive'Image (AQ.Contract_Version)
              & Positive'Image (IQ.Contract_Version) & Positive'Image (NQ.Contract_Version)
              & Positive'Image (Q.Contract_Version) = " 1 1 1 1 1", "all committed contracts must be version 1");
      Create (Root, Paths, Identities);
      All_Writers (Paths, 0);
      declare
         Before : constant String := Digest (Root);
         CG : constant CQ.Guard := CQ.Hold (To_String (Paths (Coordinator)), To_String (Identities (Coordinator)));
         AG : constant AQ.Guard := AQ.Hold (To_String (Paths (Assessment)), To_String (Identities (Assessment)));
         IG : constant IQ.Guard := IQ.Hold (To_String (Paths (Improvement)), To_String (Identities (Improvement)));
         NG : constant NQ.Guard := NQ.Hold (To_String (Paths (Execution)), To_String (Identities (Execution)));
         Data : constant Ada_Quality_Summary.Repository.Snapshot := Q.Load (AG);
      begin
         Assert (CQ.Ready (CG) and then AQ.Ready (AG) and then IQ.Ready (IG) and then NQ.Ready (NG)
                 and then Q.Ready (AG), "all five owner contracts must retain actual simultaneous holds");
         Assert (CQ.Schema_Version (CG) = 3 and then AQ.Schema_Version (AG) = 8
                 and then IQ.Schema_Version (IG) = 8 and then NQ.Schema_Version (NG) = 1,
                 "each held owner must bind its supported schema");
         Assert (Ada_Quality_Summary.Repository.Identity (Data) = Q.Snapshot_Identity (AG)
                 and then Q.Identity (AG) = To_String (Identities (Assessment)),
                 "summary DTO identity must bind the held assessment snapshot, separately from its UUID");
         All_Writers (Paths, 23);
         Assert (Digest (Root) = Before, "consistent collection changed owner state bytes");
      end;
      All_Writers (Paths, 0);
   end Check_Consistent_Contracts;

   procedure Check_Last_Acquisition_Unwinds (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Root : constant String := T.Fresh_Temp_Dir ("snapshot-last-owner-refusal");
      Paths, Identities : Texts;
      Rejected : Boolean := False;
   begin
      Create (Root, Paths, Identities);
      declare
         Before : constant String := Digest (Root);
      begin
         begin
            declare
               CG : constant CQ.Guard := CQ.Hold
                 (To_String (Paths (Coordinator)), To_String (Identities (Coordinator)));
               AG : constant AQ.Guard := AQ.Hold (To_String (Paths (Assessment)), To_String (Identities (Assessment)));
               IG : constant IQ.Guard := IQ.Hold
                 (To_String (Paths (Improvement)), To_String (Identities (Improvement)));
               NG : constant NQ.Guard := NQ.Hold (To_String (Paths (Execution)), "wrong-persistent-identity");
            begin
               Assert (CQ.Ready (CG) and then AQ.Ready (AG) and then IQ.Ready (IG) and then NQ.Ready (NG),
                       "constructed owner guards must be valid");
            end;
         exception
            when NQ.Refused => Rejected := True;
         end;
         Assert (Rejected, "last owner identity mismatch must refuse collection");
         Assert (Digest (Root) = Before, "failed collection changed unrelated owner state");
      end;
      All_Writers (Paths, 0);
   end Check_Last_Acquisition_Unwinds;

   procedure Check_Active_Writer_Unwinds (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Root : constant String := T.Fresh_Temp_Dir ("snapshot-active-owner-refusal");
      Paths, Identities : Texts;
      Existing : A.Store;
      Rejected : Boolean := False;
   begin
      Create (Root, Paths, Identities);
      A.Open (Existing, To_String (Paths (Assessment)), Create_If_Missing => False);
      declare
         Before : constant String := Digest (Root);
      begin
         begin
            declare
               CG : constant CQ.Guard := CQ.Hold
                 (To_String (Paths (Coordinator)), To_String (Identities (Coordinator)));
               AG : constant AQ.Guard := AQ.Hold (To_String (Paths (Assessment)), To_String (Identities (Assessment)));
            begin
               Assert (CQ.Ready (CG) and then AQ.Ready (AG), "constructed owner guards must be valid");
            end;
         exception
            when AQ.Refused => Rejected := True;
         end;
         Assert (Rejected, "active external assessment writer must refuse collection");
         Assert (Digest (Root) = Before, "busy-owner collection failure changed unrelated state");
         Assert (Writer (Coordinator, To_String (Paths (Coordinator))) = 0,
                 "later owner refusal leaked an earlier coordinator hold");
      end;
      A.Close (Existing);
      All_Writers (Paths, 0);
   end Check_Active_Writer_Unwinds;

   procedure Check_Inventory (Item : in out Fixture) is
      pragma Unreferenced (Item);
      package B renames QM_Backup_Inventory;
      use type B.Byte_Count;
      use type B.Role;
      Root : constant String := T.Fresh_Temp_Dir ("coordinated-inventory");
      Paths, Identities : Texts;
      Inputs : B.Bindings;
      Registered : B.Projects (1 .. 2);
      Second : constant String := Root & "/second";
      Link : constant String := Second & "/.model_runner/unexpected-link";
      Second_Store : N.Store;
      Status : E.Error_Info;
      Files : B.Requirements (1 .. 4);
      Staged : Natural := 0;
      Tamper : Boolean := False;
      Inject_Failure : Boolean := False;
      Staging_Failed : exception;
      procedure Stage (Path, Name : String; Expected : B.Member) is
      begin
         if Staged = 0 then
            All_Writers (Paths, 23);
            Assert (Writer (Execution, Second) = 23, "last project was not held during first stage");
         end if;
         Staged := Staged + 1;
         if Inject_Failure and then Expected.Kind = B.Native_State then raise Staging_Failed; end if;
         if not Expected.Directory then
            Assert (GNAT.SHA256.Digest (Project_Tools.Files.Read_Raw_File (Path)) = Expected.SHA256,
                    "staging read differs from inventory for " & Name);
         end if;
         if Tamper and then Expected.Kind = B.Candidate_Evidence then
            T.Write_Text_File (Path, "changed by an external writer");
         end if;
      end Stage;

      procedure Reject (Required : B.Requirements; Limit : Positive := 100_000; Bytes : B.Byte_Count := 2 ** 32) is
      begin
         declare
            Unexpected : constant B.Inventory := B.Collect (Inputs, Registered, Required, Stage'Access, Limit, Bytes);
         begin
            Assert (False, "incomplete inventory accepted" & Unexpected.Bytes'Image);
         end;
      exception
         when B.Refused => null;
      end Reject;
   begin
      Create (Root, Paths, Identities);
      Ada.Directories.Create_Directory (Second);
      N.Create (Second_Store, Second, "second-snapshot-fixture", Status);
      Assert (E.Is_Ok (Status), "second native owner fixture failed");
      Registered := [(Paths (Execution), Identities (Execution)),
                     (To_Unbounded_String (Second), To_Unbounded_String (N.Project_Id (Second_Store)))];
      N.Close (Second_Store);
      for Who in Coordinator .. Improvement loop
         Inputs (B.Owner'Value (Who'Image)) := (Paths (Who), Identities (Who));
      end loop;
      for Kind in B.External_Role loop
         declare
            Index : constant Positive := B.Role'Pos (Kind) - B.Role'Pos (B.External_Role'First) + 1;
            Path : constant String := Root & "/" & Kind'Image;
         begin
            T.Write_Text_File (Path, Kind'Image);
            Files (Index) := (Kind, To_Unbounded_String (Path),
                              To_Unbounded_String (GNAT.SHA256.Digest (Project_Tools.Files.Read_Raw_File (Path))));
         end;
      end loop;
      declare
         Before : constant String := Digest (Root);
         Data : constant B.Inventory := B.Collect (Inputs, Registered, Files, Stage'Access);
      begin
         Assert (Natural (Data.Items.Length) = Staged and then Data.Bytes > 0
                 and then Natural (Data.Native.Length) = 2
                 and then Data.Native (2).Identity = Registered (2).Identity
                 and then Data.Items.Contains ("workflows/1/format.rec")
                 and then Data.Items.Contains ("workflows/2/runtime/journal")
                 and then Data.Items.Contains ("databases/coordinator")
                 and then Data.Items.Contains ("databases/assessment")
                 and then Data.Items.Contains ("databases/improvement")
                 and then (for all Source of Data.Sources => Length (Source.Snapshot) > 0),
                 "coordinated inventory missing owner inputs");
         Assert (Before = Digest (Root), "inventory changed source bytes");
      end;
      All_Writers (Paths, 0);
      Staged := 0;
      Reject (Files (1 .. 3));
      declare
         Original : constant B.Binding := Registered (2);
      begin
         Registered (2) := Registered (1);
         Reject (Files);
         Registered (2) := Original;
         Registered (2).Identity := To_Unbounded_String ("wrong-identity");
         begin
            Reject (Files);
            Assert (False, "last project mismatch should raise the owner refusal");
         exception
            when NQ.Refused => null;
         end;
         Registered (2) := Original;
      end;
      All_Writers (Paths, 0);
      Assert (Staged = 0, "missing role reached staging");
      Inject_Failure := True;
      begin
         Reject (Files);
         Assert (False, "staging failure did not propagate");
      exception
         when Staging_Failed => null;
      end;
      Inject_Failure := False;
      All_Writers (Paths, 0);
      Assert (Writer (Execution, Second) = 0, "staging failure leaked last project hold");
      Reject (Files, Limit => 4);
      Reject (Files, Bytes => 1);
      Assert (Hostkit.Fs.Create_Link (Root & "/missing", Link), "cannot create dangling link fixture");
      Reject (Files);
      Ada.Directories.Delete_File (Link);
      Tamper := True;
      Reject (Files);
      Tamper := False;
      Reject (Files);
      All_Writers (Paths, 0);
      Assert (Writer (Execution, Second) = 0, "inventory leaked the last owner guard");
      T.Cleanup (Root);
   end Check_Inventory;

   procedure Check_Staging (Item : in out Fixture) is
      pragma Unreferenced (Item);
      package B renames QM_Backup_Inventory;
      package Registry renames Ada_Quality.Storage.Registry;
      package D renames Ada.Directories;
      function U (Value : String) return Unbounded_String renames To_Unbounded_String;
      Root : constant String := T.Fresh_Temp_Dir ("portfolio");
      Project : constant String := Root & "/native";
      Target : constant String := Root & "/private";
      Orphan : constant String := Project & "/.model_runner/runtime/candidates/orphan";
      Paths, Identities : Texts;
      Inputs : B.Bindings;
      Files : B.Requirements (1 .. 2);
      Store : A.Store;
      Id : Positive;
      Result : B.Inventory;

      procedure Record_Missing_Execution is
         package Keys renames Quality_Manager.Identities;
         use Quality_Manager.Model;
         use type Interfaces.Unsigned_64;
         Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
           (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
         Work : constant C.Schema.Work_Item :=
           (Work_Id => U ("work:missing"), Global_Remediation => U ("rem:missing"),
            Project => (Identities (Assessment), Id, U (Project)), Origin => Maintenance,
            Finding_Identities => U ("finding:missing"), Priority => 1, Baseline_Assessment_Run => 1,
            Improve_Plan_Id => U ("PLAN-001"), Improve_Revision => 1, Improve_Task_Id => U ("IMP-001"),
            Improve_Content_SHA256 => U ("content"), Planned_Source_Fingerprint => U ("source"),
            Effective_Policy_Digest => U ("policy"), State => Executing, others => <>);
         Mapping : constant C.Schema.Dispatch :=
           (Dispatch_Id => U ("dispatch:missing"), Work_Id => Work.Work_Id,
            Logical_Remediation => Work.Global_Remediation,
            Improve_Task => (Work.Improve_Plan_Id, 1, Work.Improve_Task_Id),
            Native_Task_Id => U ("TASK-999"), Authorization_Id => U ("approval"), others => <>);
         Resource : constant String := "project-execution:" & Keys.Canonical_Digest
           ([Keys.Text_Value (To_String (Identities (Assessment))), Keys.Number_Value (Interfaces.Unsigned_64 (Id)),
             Keys.Text_Value (Project)]);
         CS : C.Store;
         Status : R.Operation_Result;
         Row : C.Stored_Entity;
         Value : Quality_Manager.Candidates.Evidence;
         Fence : Interfaces.Unsigned_64 := 0;
      begin
         C.Open (CS, To_String (Paths (Coordinator)), True, Status);
         Assert (Status.Kind = R.Success, "coordinator writer");
         C.Records.Save (CS, Work, Status);
         Assert (Status.Kind = R.Success, "candidate work");
         C.Records.Save (CS, Mapping, Status);
         Assert (Status.Kind = R.Success, "dispatch");
         C.Read (CS, To_String (Work.Work_Id), Row, Status);
         Assert (Status.Kind = R.Success, "candidate binding");
         Value.Work_Id := Work.Work_Id;
         Value.Work_Digest := U (Quality_Manager.Candidates.Work_Digest (To_String (Row.Payload)));
         Value.Native := (Identities (Execution), Mapping.Native_Task_Id, U ("revision-1"), U ("operation"),
                          U ("source"), U ("policy"), 2, U ("WS-999"), U ("INV-999"));
         C.Acquire_Exclusive_Lease (CS, Resource, "fixture", Now, Now + 300, Fence, Status);
         Assert (Status.Kind = R.Success, "candidate lease");
         C.Advance_Candidate (CS, Value, Executing, Awaiting_Candidate, 1, "fixture", Fence, Now, "fixture", Status);
         Assert (Status.Kind = R.Success, R.Message (Status));
         C.Close (CS, Status);
         Assert (Status.Kind = R.Success, "candidate close");
      end Record_Missing_Execution;

      procedure Git (Args : Hostkit.String_Vectors.Vector) is
         Reply : constant Hostkit.Process.Process_Outcome := Hostkit.Process.Run_Captured
           ("/usr/bin/git", Args, Working_Directory => Project, Timeout_Ms => 10_000);
      begin
         Assert (Reply.Started and then Reply.Exit_Status = 0, "could not create fixture Git history");
      end Git;

      function Stage (Leaf : String) return B.Inventory is
        (B.Stage_Portfolio (Inputs, Files, "/usr/bin/false", Target & "/" & Leaf));

      procedure Reject (Leaf : String) is
      begin
         Result := Stage (Leaf);
         Assert (False, "unsafe staging accepted");
      exception
         when Failure : B.Refused =>
            if Leaf = "missing-execution" then
               Assert (Ada.Exceptions.Exception_Message (Failure) = "missing execution record: WS-999",
                       Ada.Exceptions.Exception_Message (Failure));
            end if;
            Assert (Leaf = "first" or else not D.Exists (Target & "/" & Leaf), "failed staging left copies");
      end Reject;
   begin
      Create (Root, Paths, Identities);
      D.Create_Directory (Target);
      Assert (Hostkit.Fs.Make_Private (Target), "private staging parent");
      for Who in B.Owner loop
         Inputs (Who) := (Paths (Owner'Value (Who'Image)), Identities (Owner'Value (Who'Image)));
      end loop;
      for J in Files'Range loop
         declare
            File : constant String := Root & "/file" & J'Image;
         begin
            T.Write_Text_File (File, "fixture");
            Files (J) := ((if J = 1 then B.Configuration else B.Policy), U (File),
                          U (GNAT.SHA256.Digest (Project_Tools.Files.Read_Raw_File (File))));
         end;
      end loop;
      Reject ("empty");
      Project_Tools.Files.Write_Raw_File
        (Project & "/alire.toml", "name = ""discovered""" & ASCII.LF & "version = ""0.1.0""" & ASCII.LF);
      A.Open (Store, To_String (Paths (Assessment)));
      Id := Registry.Add_Project (Store, Project);
      Registry.Set_Enabled (Store, Id, False);
      A.Close (Store);
      Git ([U ("init"), U ("-q")]);
      Git ([U ("add"), U ("alire.toml")]);
      Git ([U ("-c"), U ("user.name=Fixture"), U ("-c"), U ("user.email=test@example.invalid"),
            U ("commit"), U ("--no-gpg-sign"), U ("-qm"), U ("fixture")]);
      Result := Stage ("first");
      Assert (Result.Evidence_Checked and then Result.Verified_Exports = 0
              and then Result.Native.First_Element.Identity = Identities (Execution)
              and then Result.Items.Contains ("git/1/HEAD") and then Result.Items.Contains ("workflows/1/format.rec")
              and then not Result.Items.Contains ("git/1/config"), "invalid portfolio");
      for Position in Result.Items.Iterate loop
         declare
            File : constant String := Target & "/first/" & B.Members.Key (Position);
            Value : constant B.Member := B.Members.Element (Position);
         begin
            Assert (D.Exists (File) and then (Value.Directory or else
                    GNAT.SHA256.Digest (Project_Tools.Files.Read_Raw_File (File)) = Value.SHA256), "bad staged copy");
         end;
      end loop;
      declare
         package Pub renames B.Publication;
         function Publish return String is
           (Pub.Publish_Portfolio (Inputs, Files, "/usr/bin/false", Target, "point"));
         Hash : constant String := Publish;
         Base : constant String := Target & "/point";
         Head : constant String := Base & "/git/1/HEAD";
         Original : constant String := Project_Tools.Files.Read_Raw_File (Head);
         procedure Invalid (Path, Expected : String) is
         begin
            Result := Pub.Verify (Path, Expected);
            Assert (False, "accepted damaged backup");
         exception
            when B.Refused => null;
         end Invalid;
      begin
         Result := Pub.Verify (Base, Hash);
         Assert (Result.Evidence_Checked and then not D.Exists (Target & "/pending-point"), "unpublished point");
         declare
            package Restore renames Pub.Restoration;
            Home : constant String := Root & "/rehearsal";
            Copy : constant String := Home & "/copy";
            Owners : B.Projects (1 .. 1) := [(U (Project), Identities (Execution))];
            function Stage_Copy (Path : String) return B.Inventory is
              (Restore.Stage (Base, Hash, "/usr/bin/false", Path, Inputs, Owners));
            procedure Deny (Path : String) is
            begin
               Result := Stage_Copy (Path);
               Assert (False, "unsafe restore succeeded");
            exception
               when B.Refused => null;
            end Deny;
         begin
            D.Create_Directory (Home);
            Assert (Hostkit.Fs.Make_Private (Home), "restore privacy");
            Deny (Target & "/copy");
            Owners (1).Path := U (Root & "/other");
            Deny (Copy);
            Owners (1).Path := U (Project);
            Owners (1).Identity := U ("wrong");
            Deny (Copy);
            Owners (1).Identity := Identities (Execution);
            Inputs (B.Assessment).Identity := U ("wrong");
            Deny (Copy);
            Inputs (B.Assessment).Identity := Identities (Assessment);
            Assert (not D.Exists (Copy) and then not D.Exists (Home & "/pending-restore-copy"), "restore leak");
            D.Create_Directory (Home & "/pending-restore-copy");
            Deny (Copy);
            D.Delete_Directory (Home & "/pending-restore-copy");
            Result := Stage_Copy (Copy);
            Assert (Result.Items.Contains ("projects/1/.git/HEAD") and then
                    Result.Items.Contains ("projects/1/.model_runner/format.rec"), "missing restore layout");
            Deny (Copy);
            D.Delete_File (Copy & "/projects/1/.git/HEAD");
            begin
               Result := Restore.Recheck (Copy, "point", Hash, "/usr/bin/false", Inputs, Owners);
               Assert (False, "accepted damaged restore");
            exception
               when B.Refused => null;
            end;
            Assert (Project_Tools.Files.Read_Raw_File (Head) = Original, "backup changed during restore");
         end;
         Invalid (Base, "bad");
         Invalid (Target & "/first", Hash);
         begin
            Assert (Publish = "", "overwrote point");
            Assert (False, "duplicate publication");
         exception
            when B.Refused => null;
         end;
         T.Write_Text_File (Base & "/extra", "extra");
         Invalid (Base, Hash);
         D.Delete_File (Base & "/extra");
         Project_Tools.Files.Write_Raw_File (Head, [1 .. Original'Length => 'x']);
         Invalid (Base, Hash);
         D.Delete_File (Head);
         Invalid (Base, Hash);
         Project_Tools.Files.Write_Raw_File (Head, Original);
         Result := Pub.Verify (Base, Hash);
         D.Rename (Base, Target & "/pending-point");
         Invalid (Target & "/pending-point", Hash);
         D.Rename (Target & "/pending-point", Base);
         declare
            Path : constant String := Base & "/manifest.v1";
            Raw : constant String := Project_Tools.Files.Read_Raw_File (Path);
            Cut : constant String := Raw (Raw'First .. Raw'Last - 3);
            Other : String := Raw;
         begin
            Other (Other'First + 3) := 'X';
            Project_Tools.Files.Write_Raw_File (Path, Other);
            Invalid (Base, GNAT.SHA256.Digest (Other));
            Project_Tools.Files.Write_Raw_File (Path, Cut);
            Invalid (Base, GNAT.SHA256.Digest (Cut));
         end;
         T.Write_Text_File (Base & "/manifest.v1", "broken");
         Invalid (Base, Hash);
      end;
      declare
         package Sch renames B.Publication.Schedule;
         use type Sch.Outcome;
         State : constant String := Root & "/journal";
         Journal : constant String := State & "/backup-schedule.v1";
         Report : Sch.Report;
         function Tick (Time : Sch.Timestamp; Mode : Sch.Action := Sch.Tick; Token, Protected_Id : String := "";
                        Retain : Positive := 1) return Sch.Report is
           (Sch.Portfolio (Inputs, Files, "/usr/bin/false", Target, State, Time, 10, Retain, Mode,
                           Token, Protected_Id));
         procedure Deny (Time : Sch.Timestamp; Mode : Sch.Action; Token : String := "") is
         begin
            Report := Tick (Time, Mode, Token);
            Assert (False, "unsafe backup schedule operation");
         exception
            when B.Refused => null;
         end Deny;
      begin
         D.Create_Directory (State);
         Assert (Hostkit.Fs.Make_Private (State), "private journal");
         Assert (Tick (100, Sch.Preview).State = Sch.Due and then not D.Exists (Journal), "preview wrote state");
         Deny (100, Sch.Prune);
         Report := Tick (100);
         Assert (Report.State = Sch.Published and then Report.Retained = 1, "first scheduled backup");
         declare
            First : constant String := To_String (Report.SHA256);
            Initial : constant String := Project_Tools.Files.Read_Raw_File (Journal);
            Latest : constant String := Target & "/scheduled-110";
         begin
            Assert (Tick (109).State = Sch.Idle and then Tick (109, Sch.Preview).State = Sch.Idle, "early backup");
            Deny (99, Sch.Tick);
            Deny (109, Sch.Prune);
            Assert (Tick (110, Sch.Preview).State = Sch.Due, "interval boundary");
            Assert (Tick (110).Retained = 2, "second publication");
            declare
               Full : constant String := Project_Tools.Files.Read_Raw_File (Journal);
               End_Of_Seal : constant Natural := Ada.Strings.Fixed.Index (Full, "9:COMMITTED", Ada.Strings.Backward);
               Before : constant String := Digest (Target);
            begin
               Assert (End_Of_Seal > Initial'Length, "missing commit event");
               Project_Tools.Files.Write_Raw_File (Journal, Full (1 .. End_Of_Seal - 1));
               Deny (111, Sch.Prune);
               Assert (Tick (111).State = Sch.Reconciled and then Digest (Target) = Before,
                       "failed to adopt a fully published point");
               Assert (Tick (111, Sch.Preview, Protected_Id => First).State = Sch.Idle, "protected point retired");
               Assert (Tick (111, Sch.Preview, Retain => 2).State = Sch.Idle, "retention count ignored");
               Report := Tick (111, Sch.Preview);
               Assert (Report.State = Sch.Proposed and then Report.SHA256 = First and then Report.Retained = 2
                       and then Digest (Target) = Before and then Project_Tools.Files.Read_Raw_File (Journal) = Full,
                       "retention preview changed evidence");
               declare
                  Token : constant String := To_String (Report.Approval);
               begin
                  Deny (111, Sch.Prune, "stale");
                  T.Write_Text_File (Latest & "/unknown", "do not remove");
                  Deny (111, Sch.Prune, Token);
                  Assert (D.Exists (Target & "/scheduled-100"), "last healthy backup lost");
                  D.Delete_File (Latest & "/unknown");
                  Report := Tick (111, Sch.Prune, Token);
                  Assert (Report.State = Sch.Pruned and then Report.Retained = 1 and then D.Exists (Latest)
                          and then not D.Exists (Target & "/scheduled-100") and then D.Exists (Target & "/first"),
                          "wrong backup retired");
                  Deny (111, Sch.Prune, Token);
                  declare
                     History : constant String := Project_Tools.Files.Read_Raw_File (Journal);
                     Mark : constant Natural := Ada.Strings.Fixed.Index (History, "7:REMOVED", Ada.Strings.Backward);
                  begin
                     Assert (Mark > Full'Length, "missing retirement commit");
                     Project_Tools.Files.Write_Raw_File (Journal, History (1 .. Mark - 1));
                     Assert (Tick (112).State = Sch.Reconciled, "completed removal not reconciled");
                     Assert (Project_Tools.Files.Read_Raw_File (Journal) = History, "unexpected replay history");
                  end;
               end;
            end;
            declare
               Full : constant String := Project_Tools.Files.Read_Raw_File (Journal);
            begin
               Project_Tools.Files.Write_Raw_File (Journal, Full (1 .. Full'Last - 3));
               Deny (120, Sch.Tick);
               Project_Tools.Files.Write_Raw_File (Journal, Full);
               Assert (Tick (112).State = Sch.Idle, "journal replay after pruning");
               declare
                  Backup : constant B.Requirement := Files (1);
               begin
                  Files (1).SHA256 := U ("wrong");
                  Deny (120, Sch.Tick);
                  Files (1) := Backup;
                  Assert (Tick (121).State = Sch.Reconciled, "failed attempt not reconciled");
                  Assert (Tick (121).State = Sch.Published, "recovery did not permit next backup");
               end;
               declare
                  package Lock renames Hostkit.Lease_Files;
                  Busy : Lock.Lease;
                  use type Lock.Open_Outcome;
               begin
                  Assert (Lock.Open (Journal, Lock.Exclusive, True, Busy) = Lock.Opened, "fixture lease");
                  Deny (131, Sch.Tick);
                  Lock.Release (Busy);
                  Assert (Tick (122).State = Sch.Idle, "lease refusal changed schedule");
               end;
            end;
         end;
      end;
      declare
         Before : constant String := Digest (Target);
      begin
         Reject ("first");
         D.Create_Path (Orphan);
         Reject ("orphan");
         D.Delete_Directory (Orphan);
         T.Write_Text_File (Project & "/.git/objects/info/alternates", "/missing");
         Reject ("alternate");
         D.Delete_File (Project & "/.git/objects/info/alternates");
         T.Write_Text_File (Project & "/.git/HEAD", "ref: refs/heads/missing");
         Reject ("missing");
         D.Copy_File (Target & "/first/git/1/HEAD", Project & "/.git/HEAD", "mode=overwrite");
         Record_Missing_Execution;
         Reject ("missing-execution");
         Assert (Before = Digest (Target), "existing staged copy changed");
      end;
      All_Writers (Paths, 0);
      T.Cleanup (Root);
   end Check_Staging;

   procedure Check_Graph (Item : in out Fixture) is
      pragma Unreferenced (Item);
      package G renames Quality_Manager.Storage.Portfolio;
      package D renames Ada.Directories;
      Root : constant String := T.Fresh_Temp_Dir ("dependency-graph");
      Project : constant String := Root & "/consumer";
      Lib : constant String := Root & "/library";
      LF : constant Character := ASCII.LF;
      Header : constant String := "[solution]" & LF & "[solution.context]" & LF & "solved = true" & LF
        & "[[solution.state]]" & LF & "crate = ""library""" & LF
        & "transitivity = ""direct""" & LF & "versions = ""*""" & LF;
      Manifest : constant String := "name = ""consumer""" & LF & "version = ""1.0.0""" & LF
        & "[[depends-on]]" & LF & "library = ""*""" & LF;
      Paths, Identities : Texts;
      Store : A.Store;
      DB : C.Store;
      Status : R.Operation_Result;
      Id : Positive;
      Value, Saved : G.Graph;
      Extra : constant String := Project & "/tests";
      use type G.Graph;
      package Checks renames G.Algorithms.Invalidation;
      package Qual renames Quality_Manager.Qualification;
      use type Qual.Gate_State;
      Original, Archive : Checks.Receipt;
      Hash : constant Unbounded_String := To_Unbounded_String (GNAT.SHA256.Digest ("test"));
      Evidence : constant Qual.Witness :=
        (1, Qual.Dependency_Qualifier, Qual.Satisfied, Hash, Hash, To_Unbounded_String ("proof"), Hash, 1, 100);
      function Bind (Gen : Positive) return Checks.Receipt is
        (Checks.Bind (DB, Gen, To_String (Identities (Assessment)), G.Algorithms.Key (Saved.Nodes.First_Element),
                      Evidence));
      function Current (Receipt : Checks.Receipt; Gen : Positive; Changed : Boolean := False) return Boolean is
         Copy : Qual.Witness := Evidence;
      begin
         if Changed then Append (Copy.Evidence_Id, "2"); end if;
         Checks.Revalidate (DB, Gen, To_String (Identities (Assessment)), G.Algorithms.Key (Saved.Nodes.First_Element),
                            Receipt, Copy);
         return Copy.State = Qual.Satisfied;
      end Current;
      procedure Concurrent_Replay is
         task type Writer is
            entry Outcome (OK : out Boolean);
         end Writer;
         task body Writer is
            Match : Boolean := False;
         begin
            begin
               Match := G.Capture (DB, 1, To_String (Paths (Assessment)), To_String (Identities (Assessment))) = Saved;
            exception
               when others => Match := False;
            end;
            accept Outcome (OK : out Boolean) do OK := Match; end Outcome;
         end Writer;
         First, Second : Writer;
         Left, Right : Boolean;
      begin
         First.Outcome (Left);
         Second.Outcome (Right);
         Assert (Left and Right, "concurrent replay failed");
      end Concurrent_Replay;
      procedure Write (Path, Content : String) renames Project_Tools.Files.Write_Raw_File;
      function Capture (Gen : Positive) return G.Graph is
        (G.Capture (DB, Gen, To_String (Paths (Assessment)), To_String (Identities (Assessment))));
      procedure Reject (Gen : Positive) is
      begin
         Value := Capture (Gen);
         Assert (False, "accepted invalid generation");
      exception
         when G.Unavailable => null;
      end Reject;
   begin
      Create (Root, Paths, Identities);
      D.Create_Path (Project & "/alire");
      D.Create_Path (Lib & "/src");
      Write (Lib & "/alire.toml", "name = ""library""" & LF & "version = ""1.0.0""" & LF);
      Write (Lib & "/src/body.adb", "first");
      Write (Project & "/alire.toml", Manifest & "[[pins]]" & LF & "library = { path = ""../library"" }" & LF);
      A.Open (Store, To_String (Paths (Assessment)));
      Id := Ada_Quality.Storage.Registry.Add_Project (Store, Project);
      Ada_Quality.Storage.Registry.Set_Enabled (Store, Id, False);
      A.Close (Store);
      C.Open (DB, To_String (Paths (Coordinator)), True, Status);
      Assert (Status.Kind = R.Success, "graph coordinator");
      Reject (1);
      Write (Project & "/alire/alire.lock", Header & "fulfilment = ""linked""" & LF
             & "[solution.state.link]" & LF & "path = ""../library""" & LF);
      Reject (2);
      Saved := Capture (1);
      Assert (Saved.Nodes.First_Element.Project.Quality_Project_Id = Id
              and then G.Mutable (Saved.Nodes.First_Element.Source.Dependencies.First_Element)
              and then Capture (1) = Saved, "wrong local resolution or replay");
      Concurrent_Replay;
      declare
         Stage : G.Overlays.Workspace;
      begin
         G.Overlays.Prepare (Stage, Saved.Nodes.First_Element.Source, "library", "missing",
                             String'(1 .. 64 => '0'), Ada_Quality.Candidate_Sources.No_Candidate);
         Assert (False, "overlay without a candidate");
      exception
         when G.Unavailable =>
            Assert (G.Overlays.Path (Stage) = "" and then G.AQ.Current (Saved.Nodes.First_Element.Source),
                    "absent overlay disturbed registered input");
      end;
      Original := Bind (1);
      Assert (Current (Original, 1) and then not Current (Original, 1, True), "witness substitution");
      Write (Lib & "/src/body.adb", "second");
      Assert (not Current (Original, 1), "mutable drift before capture");
      Reject (1);
      Value := Capture (2);
      Assert (not Current (Original, 2), "historical pin change");
      Assert (Value.Nodes.First_Element.Source.Dependencies.First_Element.Source_Identity /=
              Saved.Nodes.First_Element.Source.Dependencies.First_Element.Source_Identity, "source drift missed");
      Write (Project & "/alire.toml", Manifest);
      Write (Project & "/alire/alire.lock", Header & "fulfilment = ""solved""" & LF & "[solution.state.release]" & LF
             & "name = ""library""" & LF & "version = ""1.0.0""" & LF & "[solution.state.release.origin]" & LF
             & "url = ""https://example.invalid/library.tar""" & LF
             & "hashes = [""sha256:" & String'[1 .. 64 => 'a'] & """]" & LF);
      D.Create_Path (Extra & "/alire");
      Write (Extra & "/alire.toml", Manifest);
      D.Copy_File (Project & "/alire/alire.lock", Extra & "/alire/alire.lock");
      Value := Capture (3);
      Archive := Bind (3);
      Write (Lib & "/src/body.adb", "unrelated");
      Assert (Current (Archive, 3), "unrelated change invalidated immutable archive");
      Assert (not G.Mutable (Value.Nodes.First_Element.Source.Dependencies.First_Element), "archive mutable");
      declare
         One : constant G.Context := (Id, To_Unbounded_String (Extra), G.AQ.Test);
         function Extend (Contexts : G.Contexts) return G.Graph is
           (G.Capture (DB, 4, To_String (Paths (Assessment)), To_String (Identities (Assessment)), Contexts));
         use type G.AQ.Scope;
      begin
         begin
            Saved := Extend ([One, One]);
            Assert (False, "duplicate scope accepted");
         exception
            when G.Unavailable => null;
         end;
         declare
            Expanded : constant G.Graph := Extend ([One]);
         begin
            Assert (G.Algorithms.Components (G.Algorithms.Analyze (Expanded)).Last_Index = 3,
                    "archive endpoint not shared by scope");
            Assert (Expanded.Nodes.Last_Index = 2 and then
                    Expanded.Nodes.Last_Element.Source.Dependencies.First_Element.Kind = G.AQ.Test, "scope lost");
         end;
      end;
      C.Close (DB, Status);
      C.Open (DB, To_String (Paths (Coordinator)), False, Status);
      Assert (not Current (Archive, 3) and then Current (Archive, 4), "head or archive replay");
      Assert (G.Read (DB, 1, To_String (Identities (Assessment))) = Saved
              and then G.Read (DB, 3, To_String (Identities (Assessment))) = Value, "history changed");
      begin
         Value := G.Read (DB, 1, "wrong");
         Assert (False, "accepted wrong assessment identity");
      exception
         when G.Unavailable => null;
      end;
      Reject (5);
      C.Close (DB, Status);
      T.Cleanup (Root);
   end Check_Graph;

   procedure Check_Algorithms (Item : in out Fixture) is
      pragma Unreferenced (Item);
      package G renames Quality_Manager.Storage.Portfolio;
      package A renames G.Algorithms;
      use type A.Groups.Vector;
      use type A.Keys.Set;
      function U (Raw : String) return Unbounded_String renames To_Unbounded_String;
      function Hash (Name : String) return Unbounded_String is (U (GNAT.SHA256.Digest (Name)));
      function Node (Id : Positive; Name : String) return G.Vertex is
         Path : constant Unbounded_String := U ("/project/" & Name);
      begin
         return ((U ("registry"), Id, Path),
                 (Path, U (Name), "sha256:" & Hash (Name), Hash ("lock"), Hash ("manifest"),
                  G.AQ.Production, G.AQ.Entries.Empty_Vector));
      end Node;
      function Link (To_Node : G.Vertex; Direct : Boolean := True) return G.AQ.Dependency is
        ((To_Node.Source.Crate, U ("*"), U ("1"), G.AQ.Production, Direct, G.AQ.Local_Link,
          To_Node.Source.Root, To_Node.Source.Source_Identity, others => <>));
      X : G.Vertex := Node (1, "x");
      Y : G.Vertex := Node (2, "y");
      Z : G.Vertex := Node (3, "z");
      KX : constant String := A.Key (X);
      KY : constant String := A.Key (Y);
      KZ : constant String := A.Key (Z);
      Value : G.Graph := (1, U ("coordinator"), U ("registry"), U ("snapshot"), G.Vertices.Empty_Vector);
      First, Second : A.Analysis;
      Diff : A.Changes;
      procedure Refuse (Nodes : Positive := 512; Edges : Positive := 8192; Steps : Positive := 8_000_000) is
      begin
         Second := A.Analyze (Value, Nodes, Edges, Steps);
         Assert (False, "accepted invalid graph or exhausted budget");
      exception
         when G.Unavailable => null;
      end Refuse;
   begin
      Refuse;
      X.Source.Dependencies.Append (Link (Y));
      X.Source.Dependencies.Append (Link (Z, False));
      Y.Source.Dependencies.Append (Link (Z));
      Value.Nodes := [X, Y, Z];
      Assert (G.Downstream.Mandatory (Value, Z.Project) = [KX, KY]
              and then G.Downstream.Mandatory (Value, X.Project).Is_Empty, "mandatory closure");
      begin
         Assert (G.Downstream.Mandatory (Value, Node (4, "foreign").Project).Is_Empty, "foreign producer");
         Assert (False, "unknown producer accepted");
      exception
         when G.Unavailable => null;
      end;
      First := A.Analyze (Value);
      Assert (A.Lookup (First, KX, False, False) = [KY] and then
              A.Lookup (First, KX, True, False) = [KY, KZ] and then
              A.Lookup (First, KZ, False, True) = [KY] and then
              A.Lookup (First, KZ, True, True) = [KX, KY], "wrong direct or transitive graph");
      Assert (A.Components (First) = [[KZ], [KY], [KX]], "wrong dependency order");
      X.Source.Dependencies.Reverse_Elements;
      Value.Nodes := [Z, X, Y];
      Second := A.Analyze (Value);
      Assert (A.Components (First) = A.Components (Second) and then
              A.Compare (First, Second).Affected.Is_Empty, "graph order changed evidence");
      Refuse (Nodes => 2);
      Refuse (Edges => 2);
      Refuse (Steps => 1);
      Z.Source.Dependencies.Append (Link (Y));
      Value.Nodes := [Z, X, Y];
      Second := A.Analyze (Value);
      Diff := A.Compare (First, Second);
      Assert (A.Components (Second) = [[KY, KZ], [KX]] and then Diff.Changed = [KZ]
              and then Diff.Affected = [KX, KY, KZ], "cycle or downstream changes missed");
      Value.Nodes := [Z, Y];
      Assert (A.Compare (Second, A.Analyze (Value)).Removed = [KX] and then
              A.Compare (A.Analyze (Value), Second).Added = [KX], "addition or removal lost");
      Y.Source.Source_Identity := "sha256:" & Hash ("drift");
      Value.Nodes := [Z, Y];
      Refuse;
      Value.Nodes := [X, X];
      Refuse;
      Value.Nodes := [X];
      Second := A.Analyze (Value);
      Assert (A.Lookup (Second, KX, False, False).Contains
                (A.Target (Second, X.Source.Dependencies.Last_Element)) and then
              Natural (A.Lookup (Second, KX, True, False).Length) = 2, "external dependency missing");
   end Check_Algorithms;

   procedure Check_Orchestration (Item : in out Fixture) is separate;
   procedure Check_Reports (Item : in out Fixture) is separate;
   procedure Check_Scheduling (Item : in out Fixture) is separate;
   procedure Check_Recovery (Item : in out Fixture) is separate;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (Caller.Create ("clean observation and disaster recovery replay", Check_Recovery'Access));
      Result.Add_Test (Caller.Create ("cyclic pins, refusal, restart and drift", Check_Orchestration'Access));
      Result.Add_Test (Caller.Create ("dependency CLI reports and identity checks", Check_Reports'Access));
      Result.Add_Test (Caller.Create ("fenced dependency scheduling", Check_Scheduling'Access));
      Result.Add_Test (Caller.Create ("bounded deterministic portfolio queries", Check_Algorithms'Access));
      Result.Add_Test (Caller.Create ("persistent portfolio generations", Check_Graph'Access));
      Result.Add_Test (Caller.Create ("all five committed snapshot contracts retain consistent holds",
                                     Check_Consistent_Contracts'Access));
      Result.Add_Test (Caller.Create ("last owner identity refusal unwinds every earlier hold",
                                     Check_Last_Acquisition_Unwinds'Access));
      Result.Add_Test (Caller.Create ("active external writer refusal unwinds earlier owner hold",
                                     Check_Active_Writer_Unwinds'Access));
      Result.Add_Test (Caller.Create ("coordinated inventory limits, holds and drift", Check_Inventory'Access));
      Result.Add_Test (Caller.Create ("registered portfolio and private Git staging", Check_Staging'Access));
      return Result;
   end Suite;
   function Run is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;

begin
   if Ada.Command_Line.Argument_Count = 3 and then Ada.Command_Line.Argument (1) = "--writer" then
      declare
         Which : constant Owner := Owner'Value (Ada.Command_Line.Argument (2));
         Path : constant String := Ada.Command_Line.Argument (3);
         CS : C.Store;
         AS_Store : A.Store;
         IS_Store : I.Store;
         NS : N.Store;
         Status : R.Operation_Result;
         Native_Status : E.Error_Info;
         Recovery : N.Recovery_Report;
      begin
         case Which is
            when Coordinator =>
               C.Open (CS, Path, True, Status, Require_Existing => True);
               if Status.Kind /= R.Success then
                  Ada.Command_Line.Set_Exit_Status (23);
                  return;
               end if;
               C.Close (CS, Status);
            when Assessment =>
               A.Open (AS_Store, Path, Create_If_Missing => False);
               A.Close (AS_Store);
            when Improvement =>
               I.Open (IS_Store, Path, Writable => True);
               I.Close (IS_Store);
            when Execution =>
               N.Open (NS, Path, Recovery, Native_Status);
               if not E.Is_Ok (Native_Status) then
                  Ada.Command_Line.Set_Exit_Status (23);
                  return;
               end if;
               N.Close (NS);
         end case;
      exception
         when others => Ada.Command_Line.Set_Exit_Status (23);
      end;
   elsif Run (Reporter) /= AUnit.Success then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end State_Snapshot_Contract_Tests;
