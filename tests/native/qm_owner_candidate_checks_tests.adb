with Ada.Directories;
with Ada.Command_Line;
with Ada.Text_IO;
with Ada_Quality.Policy;
with Hostkit.FS;
with Improve.Config;
with QM_Owner_Candidate_Checks;
with QM_Protection_Candidate_Checks;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Policies;
with Quality_Manager.Protection;
with Quality_Manager.Candidates;
with Quality_Manager.Integrations.Runner.Source_Inventories;
with Quality_Manager.Qualification;
with Quality_Manager.Results;

--  Exact owner preconditions must fail before invoking native tools or creating missing databases.
procedure QM_Owner_Candidate_Checks_Tests is
   package O renames QM_Owner_Candidate_Checks;
   use type Quality_Manager.Results.Result_Kind;
   Root : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-owner-checks-");
   Coordinator : constant String := Root & "/coordinator.db";
   Quality : constant String := Root & "/quality.db";
   State : constant String := Root & "/improve.db";
   Report : O.Report;
   Result : Quality_Manager.Results.Operation_Result;
   Settings : constant Improve.Config.Settings := Improve.Config.Defaults;
   procedure Check_Owners is separate;
   procedure Check_Absent_Protection is
      package Protected_Checks renames QM_Protection_Candidate_Checks;
      Value : Protected_Checks.Report;
      Runner : Quality_Manager.Integrations.Runner.Adapter;
      Rejected : Boolean := False;
      use type Quality_Manager.Qualification.Producer_Kind;
   begin
      pragma Assert (not Protected_Checks.Is_Present (Value) and then Protected_Checks.Payload (Value) = ""
                     and then Protected_Checks.Witness_Of (Value).Producer = Quality_Manager.Qualification.No_Producer);
      begin
         declare
            Decision : constant Quality_Manager.Protection.Decision := Protected_Checks.Decision_Of (Value);
            pragma Unreferenced (Decision);
         begin
            null;
         end;
      exception
         when Constraint_Error => Rejected := True;
      end;
      pragma Assert (Rejected, "absent protection report exposed a decision");
      Protected_Checks.Inspect
        (Coordinator, Report, Runner, "/not-an-inventory-sdk", Quality_Manager.Policies.Initial_Maximum,
         Quality_Manager.Policies.Initial_Maximum, [others => <>], Value, Result);
      pragma Assert (Result.Kind /= Quality_Manager.Results.Success and then not Protected_Checks.Is_Present (Value));
      pragma Assert (not Ada.Directories.Exists (Coordinator), "absent owner evidence created a database");
   end Check_Absent_Protection;
   procedure Check_Absent is
      use type Quality_Manager.Qualification.Gate_State;
      Rejected : Boolean := False;
   begin
      pragma Assert (not O.Is_Present (Report) and then O.Payload (Report) = "");
      for Gate in Quality_Manager.Qualification.Gate_Kind loop
         pragma Assert (O.Witness_Of (Report, Gate).State = Quality_Manager.Qualification.Missing_Evidence);
      end loop;
      begin
         declare
            Value : constant Quality_Manager.Candidates.Evidence := O.Candidate_Of (Report);
            pragma Unreferenced (Value);
         begin
            null;
         end;
      exception
         when Constraint_Error => Rejected := True;
      end;
      pragma Assert (Rejected, "absent owner report exposed candidate evidence");
      Rejected := False;
      begin
         declare
            Value : constant Quality_Manager.Integrations.Runner.Source_Inventories.Report := O.Inventories (Report);
            pragma Unreferenced (Value);
         begin
            null;
         end;
      exception
         when Constraint_Error => Rejected := True;
      end;
      pragma Assert (Rejected, "absent owner report exposed source inventories");
   end Check_Absent;
begin
   Check_Absent;
   Check_Absent_Protection;
   O.Inspect
     (Coordinator, "work:missing", State, Quality, "/not-an-authorized-native-runner",
      "/not-an-authorized-inventory-sdk", Ada_Quality.Policy.Default, Settings, Report, Result);
   pragma Assert (Result.Kind /= Quality_Manager.Results.Success);
   Check_Absent;
   pragma Assert (not Ada.Directories.Exists (Coordinator));
   pragma Assert (not Ada.Directories.Exists (Quality));
   pragma Assert (not Ada.Directories.Exists (State));
   Ada.Text_IO.Put_Line ("owner candidate checks missing-store precondition PASS");
   if Ada.Command_Line.Argument_Count = 3 then Check_Owners; end if;
   Ada.Directories.Delete_Tree (Root);
end QM_Owner_Candidate_Checks_Tests;
