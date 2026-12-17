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
with GNAT.SHA256;
with Hostkit;
with Hostkit.Process;
with Project_Tools.Files;
with Project_Tools.Test_Fixtures;
with Quality_Manager.Identities;
with Quality_Manager.Journal;
with Quality_Manager.Results;
with Quality_Manager.Storage.Snapshots;
with QM_Storage_Faults;

--  Synthetic coordinator fixtures; no model, remediation or production credit.
procedure Storage_Snapshot_Tests is
   package Q renames Quality_Manager.Storage.Snapshots;
   package S renames Quality_Manager.Storage;
   package R renames Quality_Manager.Results;
   package J renames Quality_Manager.Journal;
   package T renames Project_Tools.Test_Fixtures;
   use type AUnit.Status;
   use type R.Result_Kind;
   use type J.Journal_State;
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Fixture);

   function Digest (Path : String) return String is
     (GNAT.SHA256.Digest (Project_Tools.Files.Read_Raw_File (Path)));

   function Probe (Path : String; Identity : String := "") return Integer is
      Args : Hostkit.String_Vectors.Vector;
      Result : Hostkit.Process.Process_Outcome;
   begin
      Args.Append (To_Unbounded_String (if Identity = "" then "--writer" else "--snapshot"));
      Args.Append (To_Unbounded_String (Path));
      if Identity /= "" then Args.Append (To_Unbounded_String (Identity)); end if;
      Result := Hostkit.Process.Run_Captured
        (Ada.Directories.Full_Name (Ada.Command_Line.Command_Name), Args, Timeout_Ms => 10_000);
      Assert (Result.Started and then not Result.Timed_Out, "actual coordinator probe must finish");
      return Result.Exit_Status;
   end Probe;

   procedure Create (Root : String; Path, Identity : out Unbounded_String) is
      Store : S.Store;
      Status : R.Operation_Result;
   begin
      Path := To_Unbounded_String (Root & "/coordinator.db");
      S.Open (Store, To_String (Path), True, Status);
      Assert (Status.Kind = R.Success, "coordinator fixture creation failed");
      Identity := To_Unbounded_String (S.Identity (Store));
      S.Close (Store, Status);
      Assert (Status.Kind = R.Success, "coordinator fixture close failed");
   end Create;

   procedure Refuse (Path, Identity : String; Maximum_Journals : Positive := 100_000) is
      Rejected : Boolean := False;
   begin
      begin
         declare
            Guard : constant Q.Guard := Q.Hold (Path, Identity, Maximum_Journals);
         begin
            Assert (Q.Ready (Guard), "returned coordinator guard cannot be unvalidated");
         end;
      exception
         when Q.Refused => Rejected := True;
      end;
      Assert (Rejected, "unproven coordinator snapshot admitted");
   end Refuse;

   procedure Check_Exclusion (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Root : constant String := T.Fresh_Temp_Dir ("coordinator-snapshot-exclusion");
      Path, Identity : Unbounded_String;
      Store, Reader : S.Store;
      Status : R.Operation_Result;
   begin
      Create (Root, Path, Identity);
      S.Open (Store, To_String (Path), True, Status, Require_Existing => True);
      Assert (Status.Kind = R.Success, "existing coordinator writer could not open");
      Assert (Probe (To_String (Path), To_String (Identity)) = 23, "writer excludes separate coordinator snapshot");
      S.Close (Store, Status);
      declare
         Before : constant String := Digest (To_String (Path));
         Guard : Q.Guard := Q.Hold (To_String (Path), To_String (Identity));
      begin
         Assert (Q.Ready (Guard) and then Q.Identity (Guard) = To_String (Identity)
                 and then Q.Schema_Version (Guard) = 3 and then Q.Generation (Guard) > 0
                 and then Q.Snapshot_Identity (Guard) /= ""
                 and then Q.Location (Guard) = Ada.Directories.Full_Name (To_String (Path)),
                 "coordinator hold must bind authoritative descriptors");
         Assert (Probe (To_String (Path)) = 23, "coordinator hold excludes actual separate writer");
         S.Open (Reader, To_String (Path), False, Status, Require_Existing => True);
         Assert (Status.Kind = R.Success, "independent coordinator reader remains available");
         S.Close (Reader, Status);
         Assert (Digest (To_String (Path)) = Before, "coordinator hold changed persistent bytes");
         Q.Release (Guard);
         Q.Release (Guard);
         Assert (not Q.Ready (Guard) and then Q.Identity (Guard) = "" and then Q.Schema_Version (Guard) = 0
                 and then Q.Generation (Guard) = 0 and then Q.Location (Guard) = ""
                 and then Q.Snapshot_Identity (Guard) = "", "released coordinator hold retained descriptors");
      end;
      Assert (Probe (To_String (Path)) = 0, "explicit coordinator release leaked lock");
      declare
         Guard : constant Q.Guard := Q.Hold (To_String (Path), To_String (Identity));
      begin
         Assert (Q.Ready (Guard), "coordinator scope guard did not open");
      end;
      Assert (Probe (To_String (Path)) = 0, "coordinator finalization leaked lock");
      T.Cleanup (Root);
   end Check_Exclusion;

   procedure Check_Refusals (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Root : constant String := T.Fresh_Temp_Dir ("coordinator-snapshot-refusals");
      Path, Identity : Unbounded_String;
      Previous : Unbounded_String;
   begin
      Refuse (Root & "/missing/deep/state.db", "unknown-owner");
      Assert (not Ada.Directories.Exists (Root & "/missing"), "missing coordinator hold created directories");
      Create (Root, Path, Identity);
      declare
         Before : constant String := Digest (To_String (Path));
      begin
         Refuse (To_String (Path), "");
         Refuse (To_String (Path), "wrong-owner");
         Assert (Digest (To_String (Path)) = Before, "identity refusal changed coordinator state");
      end;
      Previous := To_Unbounded_String (QM_Storage_Faults.Replace (To_String (Path), "metadata:schema", 3, "2"));
      declare
         Before : constant String := Digest (To_String (Path));
      begin
         Refuse (To_String (Path), To_String (Identity));
         Assert (Digest (To_String (Path)) = Before, "snapshot hold migrated legacy coordinator schema");
      end;
      Previous := To_Unbounded_String
        (QM_Storage_Faults.Replace (To_String (Path), "metadata:schema", 3, To_String (Previous)));
      T.Write_Text_File (To_String (Path) & ".wal", "corrupt pending WAL");
      declare
         Before : constant String := Digest (To_String (Path));
         WAL : constant String := Digest (To_String (Path) & ".wal");
      begin
         Refuse (To_String (Path), To_String (Identity));
         Assert (Digest (To_String (Path)) = Before and then Digest (To_String (Path) & ".wal") = WAL,
                 "coordinator snapshot recovered or rewrote pending WAL");
      end;
      T.Cleanup (Root);
   end Check_Refusals;

   procedure Advance (Store : in out S.Store; From_State, To_State : J.Journal_State) is
      Status : R.Operation_Result;
   begin
      S.Advance_Operation (Store, 1, From_State, To_State, "synthetic", "synthetic fixture transition", Status);
      Assert (Status.Kind = R.Success, "supported synthetic coordinator transition failed");
   end Advance;

   procedure Check_Journals (Item : in out Fixture) is
      pragma Unreferenced (Item);
   begin
      for State in J.Journal_State loop
         declare
            Root : constant String := T.Fresh_Temp_Dir ("coordinator-snapshot-journal");
            Path, Identity : Unbounded_String;
            Store : S.Store;
            Status : R.Operation_Result;
         begin
            Create (Root, Path, Identity);
            S.Open (Store, To_String (Path), True, Status, Require_Existing => True);
            Assert (Status.Kind = R.Success, "journal fixture open failed");
            S.Prepare_Operation (Store, 1, "snapshot-fixture", "synthetic intent", "synthetic", Status);
            Assert (Status.Kind = R.Success, "supported journal intent failed");
            if State in J.Invoking | J.Reconciling | J.Committed then Advance (Store, J.Prepared, J.Invoking); end if;
            if State in J.Reconciling | J.Committed then Advance (Store, J.Invoking, J.Reconciling); end if;
            if State = J.Committed then Advance (Store, J.Reconciling, J.Committed);
            elsif State in J.Aborted | J.Needs_Intervention then Advance (Store, J.Prepared, State);
            end if;
            S.Close (Store, Status);
            declare
               Before : constant String := Digest (To_String (Path));
            begin
               if State in J.Invoking | J.Reconciling | J.Needs_Intervention then
                  Refuse (To_String (Path), To_String (Identity));
               else
                  declare
                     Guard : constant Q.Guard := Q.Hold (To_String (Path), To_String (Identity));
                  begin
                     Assert (Q.Ready (Guard), "prepared or reconciled terminal coordinator intent was refused");
                  end;
               end if;
               Assert (Digest (To_String (Path)) = Before, "journal inspection mutated coordinator failure state");
            end;
            T.Cleanup (Root);
         end;
      end loop;
   end Check_Journals;

   procedure Check_Complete_Scan (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Root : constant String := T.Fresh_Temp_Dir ("coordinator-snapshot-complete-scan");
      Path, Identity : Unbounded_String;
      Store : S.Store;
      Status : R.Operation_Result;
      Rows : S.Entity_Vectors.Vector;
      Previous : Unbounded_String;
   begin
      Create (Root, Path, Identity);
      S.Open (Store, To_String (Path), True, Status, Require_Existing => True);
      Assert (Status.Kind = R.Success, "bounded journal fixture open failed");
      for Operation in 1 .. 3 loop
         S.Prepare_Operation (Store, Quality_Manager.Identities.Operation_Id (Operation),
                              "snapshot-fixture", "synthetic intent", "synthetic", Status);
         Assert (Status.Kind = R.Success, "bounded journal fixture intent failed");
      end loop;
      S.List (Store, S.Journal_Record, Rows, 3, Status);
      Assert (Status.Kind = R.Success and then Natural (Rows.Length) = 3, "complete fixture journal rows missing");
      S.Close (Store, Status);
      Refuse (To_String (Path), To_String (Identity), Maximum_Journals => 2);
      declare
         Guard : constant Q.Guard := Q.Hold (To_String (Path), To_String (Identity), Maximum_Journals => 3);
      begin
         Assert (Q.Ready (Guard), "exact complete journal boundary was refused");
      end;
      Previous := To_Unbounded_String
        (QM_Storage_Faults.Replace (To_String (Path), To_String (Rows.Last_Element.Entity_Key), 3, "UNKNOWN"));
      Refuse (To_String (Path), To_String (Identity));
      Assert (Previous = To_Unbounded_String (J.Journal_State'Image (J.Prepared)), "unknown-state fixture mismatch");
      T.Cleanup (Root);
   end Check_Complete_Scan;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (Caller.Create ("coordinator process exclusion and descriptor lifetime", Check_Exclusion'Access));
      Result.Add_Test (Caller.Create ("coordinator identity, schema and WAL refusal", Check_Refusals'Access));
      Result.Add_Test (Caller.Create ("coordinator external journal state quiescence", Check_Journals'Access));
      Result.Add_Test
        (Caller.Create ("coordinator journal scan completeness and unknown state", Check_Complete_Scan'Access));
      return Result;
   end Suite;
   function Run is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
   Outcome : AUnit.Status;
begin
   if Ada.Command_Line.Argument_Count >= 2 then
      declare
         Path : constant String := Ada.Command_Line.Argument (2);
      begin
         if Ada.Command_Line.Argument (1) = "--writer" then
            declare
               Store : S.Store;
               Status : R.Operation_Result;
               Opened : Boolean;
            begin
               S.Open (Store, Path, True, Status, Require_Existing => True);
               Opened := Status.Kind = R.Success;
               S.Close (Store, Status);
               Ada.Command_Line.Set_Exit_Status (if Opened then 0 else 23);
            end;
         else
            begin
               declare
                  Guard : constant Q.Guard := Q.Hold (Path, Ada.Command_Line.Argument (3));
               begin
                  Ada.Command_Line.Set_Exit_Status (if Q.Ready (Guard) then 0 else 23);
               end;
            exception
               when Q.Refused => Ada.Command_Line.Set_Exit_Status (23);
            end;
         end if;
      end;
      return;
   end if;
   Outcome := Run (Reporter);
   if Outcome /= AUnit.Success then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure); end if;
end Storage_Snapshot_Tests;
