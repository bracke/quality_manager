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
with Ada_Quality_Summary.Repository.Quiescence;
with GNAT.SHA256;
with Hostkit;
with Hostkit.Process;
with Improve.Storage.Snapshots;
with Model_Runner.Errors;
with Model_Runner.Framework.State_Snapshots;
with Model_Runner.Framework.Stores;
with Project_Tools.Files;
with Project_Tools.Test_Fixtures;
with Quality_Manager.Results;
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

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (Caller.Create ("all five committed snapshot contracts retain consistent holds",
                                     Check_Consistent_Contracts'Access));
      Result.Add_Test (Caller.Create ("last owner identity refusal unwinds every earlier hold",
                                     Check_Last_Acquisition_Unwinds'Access));
      Result.Add_Test (Caller.Create ("active external writer refusal unwinds earlier owner hold",
                                     Check_Active_Writer_Unwinds'Access));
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
