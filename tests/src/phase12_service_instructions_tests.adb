with Ada.Command_Line;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with Model_Runner.Errors;
with Model_Runner.Framework.Records;
with Model_Runner.Framework.Stores;
with Model_Runner.Framework.Tasks;

--  Check the observed audit-step exhaustion at the public admitted task boundary.
procedure Phase12_Service_Instructions_Tests is
   package F renames Model_Runner.Framework;
   use type AUnit.Status;
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Fixture);
   procedure Check_Instructions (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Store : F.Stores.Store;
      Status : Model_Runner.Errors.Error_Info;
      Definition : F.Records.Item;
      Notes : Unbounded_String;
   begin
      F.Stores.Open_To_Read (Store, Ada.Command_Line.Argument (1), Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read isolated admitted service task");
      F.Tasks.Definition (Store, "TASK-023", Definition, Status);
      Assert (Model_Runner.Errors.Is_Ok (Status), "read service deliverable instructions through public API");
      Assert (F.Records.Get (Definition, "kind") = "phase12_service_audit", "retain the narrow audit kind");
      Notes := To_Unbounded_String (F.Records.Get (Definition, "notes"));
      F.Stores.Close (Store);
      for Required of F.Name_Lists.Vector'
        (["Read only the proof once", "Create the missing audit directly with write_file",
          "Do not inspect source, binaries, earlier audits or directories", "status: complete"])
      loop
         Assert (Ada.Strings.Fixed.Index (To_String (Notes), Required) > 0,
                 "bounded service audit omitted necessary deliverable guidance: " & Required);
      end loop;
   end Check_Instructions;
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Tests : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Tests.Add_Test (Caller.Create ("bounded service audit deliverable", Check_Instructions'Access));
      return Tests;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Ada.Command_Line.Argument_Count /= 1 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   if Execute (Reporter) = AUnit.Failure then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure); end if;
end Phase12_Service_Instructions_Tests;
