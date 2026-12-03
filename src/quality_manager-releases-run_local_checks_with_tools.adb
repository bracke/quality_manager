separate (Quality_Manager.Releases)
procedure Run_Local_Checks_With_Tools
  (Item                  : in out Context;
   Operation             : Quality_Manager.Identities.Operation_Id;
   Project_Path          : String;
   Candidate_Commit      : String;
   Source_Fingerprint    : String;
   Release_Config_Digest : String;
   Coverage_Basis_Points : Natural;
   Proof_Applicable      : Boolean;
   Alire_Executable      : String;
   Git_Executable        : String;
   Checks                : out Check_Results;
   Result                : out Operation_Result) is
   Key : constant String :=
     "release-checks:"
     & Ada.Strings.Fixed.Trim
         (Quality_Manager.Identities.Operation_Id'Image (Operation), Ada.Strings.Both);
   Stored : Quality_Manager.Storage.Stored_Entity;
   Journal : Quality_Manager.Storage.Stored_Entity;
   Args : Quality_Manager.Integrations.Processes.String_Vectors.Vector;
   Output, Commit : Unbounded_String;
   Source_Before, Source_After : Unbounded_String;
   First_Build, Second_Build : Unbounded_String;
   First_Workspace, Second_Workspace : Unbounded_String;
   Inventory : Quality_Manager.Release_Policy.Inventory;
   Copies_Ready : Boolean := False;
   Proof_Evidence_Incompatible : Boolean := False;
   Inventory_Limited : Boolean := False;
   Command_Result : Operation_Result;
   Infrastructure_Failure : Boolean := False;

   procedure Decode_Stored is
      Payload : constant String := To_String (Stored.Payload);
   begin
      if JSON_Natural (Payload, "checks_contract_version") /= 3 then
         Result := Make_Result
           (Incompatible_Contract, "obsolete local-check evidence requires requalification",
            "qm.release.check-version");
         return;
      end if;
      Checks :=
        (Candidate_Commit => To_Unbounded_String (JSON_String (Payload, "candidate_commit")),
         Source_Fingerprint => To_Unbounded_String (JSON_String (Payload, "source_fingerprint")),
         Release_Config_Digest => To_Unbounded_String
           (JSON_String (Payload, "release_config_digest")),
         Clean_Build => JSON_Boolean (Payload, "clean_build"),
         Reproducible_Build => JSON_Boolean (Payload, "reproducible_build"),
         Source_Unchanged => JSON_Boolean (Payload, "source_unchanged"),
         Git_Clean => JSON_Boolean (Payload, "git_clean"),
         AUnit_Passed => JSON_Boolean (Payload, "aunit_passed"),
         Proof_Applicable => JSON_Boolean (Payload, "proof_applicable"),
         GNATprove_Passed => JSON_Boolean (Payload, "gnatprove_passed"),
         Coverage_Basis_Points => JSON_Natural (Payload, "coverage_basis_points"),
         Release_Checks_Passed => JSON_Boolean (Payload, "release_checks_passed"));
      Proof_Evidence_Incompatible := JSON_Boolean (Payload, "proof_evidence_incompatible");
      Inventory_Limited := JSON_Boolean (Payload, "inventory_limited");
      if To_String (Checks.Candidate_Commit) /= Candidate_Commit
        or else To_String (Checks.Source_Fingerprint) /= Source_Fingerprint
        or else To_String (Checks.Release_Config_Digest) /= Release_Config_Digest
        or else Checks.Proof_Applicable /= Proof_Applicable
        or else Checks.Coverage_Basis_Points /= Coverage_Basis_Points
      then
         Result := Make_Result (Integrity_Error, "local-check evidence identity mismatch", "qm.release.check-identity");
      end if;
   end Decode_Stored;

   procedure Run_Alire
     (Arguments : Quality_Manager.Integrations.Processes.String_Vectors.Vector;
      Directory : String := Project_Path) is
   begin
      Execute_Simple (Alire_Executable, Arguments, Directory, Output, Command_Result);
      if Command_Result.Kind not in Success | Negative_Result then
         Infrastructure_Failure := True;
      end if;
   end Run_Alire;

   procedure Finish_Journal is
      State : Quality_Manager.Journal.Journal_State;
   begin
      Quality_Manager.Storage.Read
        (Item.Database.all,
         "journal:" & Ada.Strings.Fixed.Trim
           (Quality_Manager.Identities.Operation_Id'Image (Operation), Ada.Strings.Both),
         Journal, Result);
      if Result.Kind /= Success then return; end if;
      State := Quality_Manager.Journal.Journal_State'Value (To_String (Journal.State));
      if State = Quality_Manager.Journal.Invoking then
         Quality_Manager.Storage.Advance_Operation
           (Item.Database.all, Operation, State, Quality_Manager.Journal.Reconciling,
            Key, "release checks observed", Result);
         State := Quality_Manager.Journal.Reconciling;
      end if;
      if Result.Kind = Success and then State = Quality_Manager.Journal.Reconciling then
         Quality_Manager.Storage.Advance_Operation
           (Item.Database.all, Operation, State, Quality_Manager.Journal.Committed,
            Key, "release checks committed", Result);
      end if;
   exception
      when Constraint_Error =>
         Result := Make_Result (Incompatible_Contract, "invalid release-check journal", "qm.release.journal");
   end Finish_Journal;

   procedure Validate_Context is
   begin
      if Item.Database = null then
         Result := Make_Result (Not_Ready, "release context is not initialized", "qm.release.context");
      elsif Operation = 0 then
         Result := Make_Result
           (Invalid_Request, "release-check operation identity is required", "qm.release.operation");
      else
         Result := Make_Result (Success);
      end if;
   end Validate_Context;

   procedure Prepare_Journal is
   begin
      Quality_Manager.Storage.Prepare_Operation
        (Item.Database.all, Operation, "release-checks",
         "project=" & Project_Path & ASCII.LF & "candidate=" & Candidate_Commit
         & ASCII.LF & "config=" & Release_Config_Digest,
         Key, Result);
      if Result.Kind /= Success then
         return;
      end if;
      Quality_Manager.Storage.Read
        (Item.Database.all,
         "journal:" & Ada.Strings.Fixed.Trim
           (Quality_Manager.Identities.Operation_Id'Image (Operation), Ada.Strings.Both),
         Journal, Result);
      if Result.Kind /= Success then
         return;
      end if;
      begin
         declare
            State : constant Quality_Manager.Journal.Journal_State :=
              Quality_Manager.Journal.Journal_State'Value (To_String (Journal.State));
         begin
            if State = Quality_Manager.Journal.Prepared then
               Quality_Manager.Storage.Advance_Operation
                 (Item.Database.all, Operation, State, Quality_Manager.Journal.Invoking,
                  Key, "starting idempotent local release checks", Result);
            elsif State not in Quality_Manager.Journal.Invoking then
               Result := Make_Result
                 (Not_Ready, "release-check journal cannot be invoked", "qm.release.journal-state");
            end if;
         end;
      exception
         when Constraint_Error =>
            Result := Make_Result
              (Incompatible_Contract, "invalid release-check journal", "qm.release.journal");
      end;
   end Prepare_Journal;

   procedure Capture_Identity is
   begin
      Quality_Manager.Reproducibility.Source_Manifest
        (Project_Path, Project_Path, Source_Before, Command_Result, Inventory.Limits);
      Inventory_Limited := Command_Result.Kind = Resource_Limit;
      if Command_Result.Kind /= Success then
         Infrastructure_Failure := True;
      end if;
      Args.Append (To_Unbounded_String ("rev-parse"));
      Args.Append (To_Unbounded_String ("HEAD"));
      Execute_Simple (Git_Executable, Args, Project_Path, Commit, Command_Result);
      if Command_Result.Kind not in Success | Negative_Result then
         Infrastructure_Failure := True;
      end if;
      Checks.Candidate_Commit := Commit;
      Checks.Source_Fingerprint := To_Unbounded_String (Source_Fingerprint);
      Checks.Release_Config_Digest := To_Unbounded_String (Release_Config_Digest);
      Checks.Coverage_Basis_Points := Coverage_Basis_Points;
      Checks.Proof_Applicable := Proof_Applicable;
   end Capture_Identity;

   procedure Run_Builds is
      First_Result, Second_Result : Operation_Result;
      procedure Prepare_Candidate (Workspace : out Unbounded_String; Outcome : out Operation_Result) is
         Arguments : Quality_Manager.Integrations.Processes.String_Vectors.Vector;
      begin
         Quality_Manager.Reproducibility.Prepare_Clean_Workspace
           (Project_Path, Operation, Workspace, Outcome, Copy_Source => False, Limits => Inventory.Limits);
         if Outcome.Kind /= Success then return; end if;
         Arguments.Append (To_Unbounded_String ("clone"));
         Arguments.Append (To_Unbounded_String ("--quiet"));
         Arguments.Append (To_Unbounded_String ("--no-hardlinks"));
         Arguments.Append (To_Unbounded_String ("--no-checkout"));
         Arguments.Append (To_Unbounded_String ("--no-local"));
         Arguments.Append (To_Unbounded_String ("--"));
         Arguments.Append (To_Unbounded_String (Project_Path));
         Arguments.Append (To_Unbounded_String (To_String (Workspace) & "/tree"));
         Execute_Simple (Git_Executable, Arguments, Project_Path, Output, Outcome);
         if Outcome.Kind /= Success then return; end if;
         Arguments.Clear;
         Arguments.Append (To_Unbounded_String ("checkout"));
         Arguments.Append (To_Unbounded_String ("--quiet"));
         Arguments.Append (To_Unbounded_String ("--detach"));
         Arguments.Append (To_Unbounded_String (Candidate_Commit));
         Arguments.Append (To_Unbounded_String ("--"));
         Execute_Simple (Git_Executable, Arguments, To_String (Workspace) & "/tree", Output, Outcome);
      end Prepare_Candidate;
   begin
      if Inventory_Limited then return; end if;
      Prepare_Candidate (First_Workspace, First_Result);
      if First_Result.Kind = Success then
         Prepare_Candidate (Second_Workspace, Second_Result);
      else
         Second_Result := First_Result;
      end if;
      Copies_Ready := First_Result.Kind = Success and then Second_Result.Kind = Success;
      if not Copies_Ready then Infrastructure_Failure := True; end if;
      Args.Clear;
      Args.Append (To_Unbounded_String ("build"));
      Args.Append (To_Unbounded_String ("--validation"));
      Args.Append (To_Unbounded_String ("--"));
      Args.Append (To_Unbounded_String ("-f"));
      if First_Result.Kind = Success then
         Run_Alire (Args, To_String (First_Workspace) & "/tree");
         First_Result := Command_Result;
      end if;
      if First_Result.Kind = Success then
         Quality_Manager.Reproducibility.Artifact_Manifest
           (To_String (First_Workspace) & "/tree", Inventory, First_Build, First_Result);
         Inventory_Limited := First_Result.Kind = Resource_Limit;
      end if;
      if Second_Result.Kind = Success and then not Inventory_Limited then
         Run_Alire (Args, To_String (Second_Workspace) & "/tree");
         Second_Result := Command_Result;
      end if;
      if Second_Result.Kind = Success and then not Inventory_Limited then
         Quality_Manager.Reproducibility.Artifact_Manifest
           (To_String (Second_Workspace) & "/tree", Inventory, Second_Build, Second_Result);
         Inventory_Limited := Second_Result.Kind = Resource_Limit;
      end if;
      Checks.Clean_Build := First_Result.Kind = Success;
      Checks.Reproducible_Build :=
        Checks.Clean_Build and then Second_Result.Kind = Success
        and then First_Build = Second_Build;
   end Run_Builds;

   procedure Run_Tests_And_Proof is
      Directory : constant String := To_String (First_Workspace) & "/tree";
   begin
      if not Copies_Ready or else Inventory_Limited then return; end if;
      if Hostkit.FS.Is_Link (Directory) then
         Infrastructure_Failure := True;
         return;
      end if;
      Args.Clear;
      Args.Append (To_Unbounded_String ("test"));
      Run_Alire (Args, Directory);
      Checks.AUnit_Passed := Command_Result.Kind = Success;
      if Proof_Applicable then
         if Inventory.Units.Is_Empty then
            Checks.GNATprove_Passed := False;
            Proof_Evidence_Incompatible := True;
         else
            for Unit of Inventory.Units loop
               declare
                  Report : constant String := Directory & "/" & To_String (Unit.Report);
               begin
                  if Ada.Directories.Exists (Report) then
                     if not Hostkit.FS.Is_Same_Or_Inside
                       (Hostkit.FS.Real_Path (Report), To_String (First_Workspace))
                     then
                        Infrastructure_Failure := True;
                        return;
                     end if;
                     Ada.Directories.Delete_File (Report);
                  end if;
               end;
            end loop;
            Args.Clear;
            Args.Append (To_Unbounded_String ("exec"));
            Args.Append (To_Unbounded_String ("--"));
            Args.Append (To_Unbounded_String ("gnatprove"));
            Args.Append (To_Unbounded_String ("-P"));
            Args.Append (To_Unbounded_String (Directory & "/" & To_String (Inventory.Project)));
            Args.Append (To_Unbounded_String ("--mode=prove"));
            Args.Append (To_Unbounded_String ("--level=2"));
            Args.Append (To_Unbounded_String ("--checks-as-errors=on"));
            Args.Append (To_Unbounded_String ("--warnings=error"));
            Args.Append (To_Unbounded_String ("--report=all"));
            Args.Append (To_Unbounded_String ("-u"));
            for Unit of Inventory.Units loop
               Args.Append (To_Unbounded_String (Ada.Directories.Simple_Name (To_String (Unit.Source))));
            end loop;
            Run_Alire (Args, Directory);
            Checks.GNATprove_Passed := Command_Result.Kind = Success
              and then Quality_Manager.Release_Policy.Valid_Proof (Directory, Inventory);
            Proof_Evidence_Incompatible := Command_Result.Kind = Success and then not Checks.GNATprove_Passed;
         end if;
      else
         Checks.GNATprove_Passed := True;
      end if;
   end Run_Tests_And_Proof;

   procedure Revalidate_Identity is
      Final_Commit, Status : Unbounded_String;
      Workspace_Source : Unbounded_String;
      Git_Status_Succeeded : Boolean;
   begin
      if Inventory_Limited then return; end if;
      Quality_Manager.Reproducibility.Source_Manifest
        (Project_Path, Project_Path, Source_After, Command_Result, Inventory.Limits);
      Inventory_Limited := Command_Result.Kind = Resource_Limit;
      if Command_Result.Kind /= Success then
         Infrastructure_Failure := True;
      end if;
      Args.Clear;
      Args.Append (To_Unbounded_String ("rev-parse"));
      Args.Append (To_Unbounded_String ("HEAD"));
      Execute_Simple (Git_Executable, Args, Project_Path, Final_Commit, Command_Result);
      if Command_Result.Kind not in Success | Negative_Result then
         Infrastructure_Failure := True;
      end if;
      Args.Clear;
      Args.Append (To_Unbounded_String ("status"));
      Args.Append (To_Unbounded_String ("--porcelain"));
      Args.Append (To_Unbounded_String ("--untracked-files=all"));
      Args.Append (To_Unbounded_String ("--ignored=matching"));
      Execute_Simple (Git_Executable, Args, Project_Path, Status, Command_Result);
      Git_Status_Succeeded := Command_Result.Kind = Success;
      if Command_Result.Kind not in Success | Negative_Result then
         Infrastructure_Failure := True;
      end if;
      Checks.Source_Unchanged := Length (Source_Before) > 0 and then Source_Before = Source_After;
      if Copies_Ready then
         for Workspace of Text_Array'(First_Workspace, Second_Workspace) loop
            Quality_Manager.Reproducibility.Source_Manifest
              (Project_Path, To_String (Workspace) & "/tree", Workspace_Source, Command_Result,
               Inventory.Limits, Inventory);
            Inventory_Limited := Inventory_Limited or else Command_Result.Kind = Resource_Limit;
            exit when Inventory_Limited;
            Checks.Source_Unchanged := Checks.Source_Unchanged
              and then Command_Result.Kind = Success and then Workspace_Source = Source_Before;
         end loop;
      end if;
      Checks.Git_Clean := Git_Status_Succeeded and then Final_Commit = Commit
        and then Final_Commit = To_Unbounded_String (Candidate_Commit)
        and then Length (Status) = 0;
      Checks.Candidate_Commit := Final_Commit;
   end Revalidate_Identity;

   function All_Checks_Pass return Boolean is
   begin
      if Commit /= To_Unbounded_String (Candidate_Commit) then return False;
      elsif not Checks.Clean_Build then return False;
      elsif not Checks.Reproducible_Build then return False;
      elsif not Checks.Source_Unchanged then return False;
      elsif not Checks.Git_Clean then return False;
      elsif not Checks.AUnit_Passed then return False;
      elsif not Checks.GNATprove_Passed then return False;
      else return not Infrastructure_Failure and then not Inventory_Limited and then not Proof_Evidence_Incompatible;
      end if;
   end All_Checks_Pass;

   procedure Save_Checks is
   begin
      Checks.Release_Checks_Passed := All_Checks_Pass;
      Stored :=
        (Internal_Id => 1, Kind => Quality_Manager.Storage.Release_Record,
         Entity_Key => To_Unbounded_String (Key), State => To_Unbounded_String ("OBSERVED"),
         Payload => To_Unbounded_String
           ("{""checks_contract_version"":3,""candidate_commit"":" & Q (To_String (Checks.Candidate_Commit))
            & ",""source_fingerprint"":" & Q (Source_Fingerprint)
            & ",""inventory_digest"":" & Q (To_String (Inventory.Digest))
            & ",""first_artifact_manifest"":" & Q (To_String (First_Build))
            & ",""second_artifact_manifest"":" & Q (To_String (Second_Build))
            & ",""source_manifest"":" & Q (To_String (Source_Before))
            & ",""release_config_digest"":" & Q (Release_Config_Digest)
            & ",""clean_build"":" & B (Checks.Clean_Build)
            & ",""reproducible_build"":" & B (Checks.Reproducible_Build)
            & ",""source_unchanged"":" & B (Checks.Source_Unchanged)
            & ",""git_clean"":" & B (Checks.Git_Clean)
            & ",""aunit_passed"":" & B (Checks.AUnit_Passed)
            & ",""proof_applicable"":" & B (Checks.Proof_Applicable)
            & ",""gnatprove_passed"":" & B (Checks.GNATprove_Passed)
            & ",""proof_evidence_incompatible"":" & B (Proof_Evidence_Incompatible)
            & ",""inventory_limited"":" & B (Inventory_Limited)
            & ",""coverage_basis_points"":" & N (Checks.Coverage_Basis_Points)
            & ",""release_checks_passed"":" & B (Checks.Release_Checks_Passed) & "}"),
         Terminal => True, Generation => 1);
      Quality_Manager.Storage.Put (Item.Database.all, Stored, Result);
   end Save_Checks;

   procedure Set_Outcome is
   begin
      if Result.Kind = Success and then Inventory_Limited then
         Result := Make_Result
           (Resource_Limit, "release inventory resource limit exceeded", "qm.release.inventory-limit");
      elsif Result.Kind = Success and then Proof_Evidence_Incompatible then
         Result := Make_Result
           (Incompatible_Contract, "GNATprove evidence does not satisfy the declared proof contract",
            "qm.release.proof-contract");
      elsif Result.Kind = Success and then Infrastructure_Failure then
         Result := Make_Result
           (Execution_Error, "release-check execution failed", "qm.release.check-execution");
      elsif Result.Kind = Success and then not Checks.Release_Checks_Passed then
         Result := Make_Result
           (Negative_Result, Check_Failure_Message (Checks, Candidate_Commit), "qm.release.checks");
      end if;
   end Set_Outcome;

   procedure Cleanup is
      Cleanup_Result : Operation_Result;
   begin
      for Workspace of Text_Array'(First_Workspace, Second_Workspace) loop
         if Length (Workspace) > 0 then
            Quality_Manager.Reproducibility.Remove_Workspace (To_String (Workspace), Operation, Cleanup_Result);
            if Cleanup_Result.Kind /= Success then Infrastructure_Failure := True; end if;
         end if;
      end loop;
   end Cleanup;
begin
   Checks := (others => <>);
   Validate_Context;
   if Result.Kind /= Success then
      return;
   end if;
   Quality_Manager.Storage.Read (Item.Database.all, Key, Stored, Result);
   if Result.Kind = Success then
      Decode_Stored;
      if Result.Kind /= Success then return; end if;
      Finish_Journal;
      Set_Outcome;
      return;
   elsif Result.Kind /= Not_Found then
      return;
   end if;
   if not Ada.Directories.Exists (Project_Path) then
      Result := Make_Result (Execution_Error, "release source is unavailable", "qm.release.source");
      return;
   end if;
   Validate_Committed_Source (Git_Executable, Project_Path, Candidate_Commit, Result);
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Release_Policy.Load (Project_Path, Inventory, Result);
   if Result.Kind /= Success then return; end if;
   Prepare_Journal;
   if Result.Kind /= Success then
      return;
   end if;
   Capture_Identity;
   Run_Builds;
   Run_Tests_And_Proof;
   Revalidate_Identity;
   Cleanup;
   if not Integrations.Processes.Fence_Allows_Execution then
      Result := Make_Result (Interrupted, "release coordinator ownership lost", "qm.release.lease-lost");
      return;
   end if;
   Save_Checks;
   if Result.Kind = Success then
      Finish_Journal;
   end if;
   Set_Outcome;
exception
   when others =>
      Cleanup;
      Result := Make_Result (Execution_Error, "release checks failed unexpectedly", "qm.release.check-execution");
end Run_Local_Checks_With_Tools;

