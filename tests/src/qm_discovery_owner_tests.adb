with Ada.Command_Line;
with Ada.Containers;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with Quality_Manager.Integrations.Quality;
with Quality_Manager.Results;

--  Executes the committed real owner's explicit read-only contract on operator-created isolated state.
procedure QM_Discovery_Owner_Tests is
   package Q renames Quality_Manager.Integrations.Quality;
   use type Ada.Containers.Count_Type;
   use type AUnit.Status;
   use type Quality_Manager.Results.Result_Kind;
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Fixture);
   procedure Check_Owner (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Adapter : Q.Adapter;
      Projects : Q.Project_Vectors.Vector;
      Result : Quality_Manager.Results.Operation_Result;
   begin
      Q.Initialize (Adapter, Ada.Command_Line.Argument (1), Ada.Command_Line.Argument (2));
      Q.Discover_Eligible
        (Adapter, Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4), Projects, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Projects.Length = 1,
              "real owner discovery accepts only enabled registered projects: "
              & Quality_Manager.Results.Message (Result));
      Assert (To_String (Projects.First_Element.Canonical_Path) = Ada.Command_Line.Argument (3) & "/enabled",
              "real owner preserves exact registry eligibility");
      Q.Discover_Eligible
        (Adapter, Ada.Command_Line.Argument (3), "123e4567-e89b-12d3-a456-426614174001", Projects, Result);
      Assert (Result.Kind /= Quality_Manager.Results.Success and then Projects.Is_Empty,
              "real owner identity substitution refuses without observations");
      Q.Initialize (Adapter, Ada.Command_Line.Argument (1), Ada.Command_Line.Argument (2) & ".missing");
      Q.Discover_Eligible
        (Adapter, Ada.Command_Line.Argument (3), Ada.Command_Line.Argument (4), Projects, Result);
      Assert (Result.Kind /= Quality_Manager.Results.Success and then Projects.Is_Empty,
              "real owner missing registry refuses without implicit creation");
   end Check_Owner;
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Tests : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Tests.Add_Test (Caller.Create ("real owner read-only discovery", Check_Owner'Access));
      return Tests;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Ada.Command_Line.Argument_Count /= 4 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   if Execute (Reporter) = AUnit.Failure then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure); end if;
end QM_Discovery_Owner_Tests;
