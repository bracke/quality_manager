with Ada.Command_Line;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Config;
with Quality_Manager.Identities;
with Quality_Manager.Policies;
with Quality_Manager.Results;
with Quality_Manager.Storage;
with Quality_Manager.Storage.Records;
with Quality_Manager.Storage.Schema;

--  Real coordinator persistence and existing policy contracts; no native or production state is used.
procedure QM_Project_Policy_Regression_Tests is
   package S renames Quality_Manager.Storage;
   package P renames Quality_Manager.Policies;
   package D renames Jsonlib.Documents;
   use type AUnit.Status;
   use type Quality_Manager.Config.Project_Mode;
   use type Quality_Manager.Results.Result_Kind;
   use type P.Permission;
   use type D.Value_Kind;
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Fixture);

   procedure Preserve_Metadata (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Store : S.Store;
      Result : Quality_Manager.Results.Operation_Result;
      Project : constant Quality_Manager.Identities.Project_Key :=
        (To_Unbounded_String ("onboarding-fixture-database"), 7,
         To_Unbounded_String (Ada.Command_Line.Argument (1)));
      Observation : S.Schema.Project :=
        (Key => Project, Enabled => True, Last_Assessment_Run => 3,
         Last_Source_Fingerprint => To_Unbounded_String ("source-before"));
      Rows : S.Entity_Vectors.Vector;
      Row : S.Stored_Entity;
      Key : Unbounded_String;
      Document : D.Document;
      Error : Jsonlib.Errors.Error_Info;
      Path : constant String := Ada.Command_Line.Argument (1) & "/observation.database";
      Note : constant String := "reviewed onboarding history survives assessment refresh";
      procedure Read_And_Check is
         Node : D.Node;
      begin
         S.Read (Store, To_String (Key), Row, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "read current project after observation update");
         Jsonlib.Parsers.Parse (To_String (Row.Payload), Document, Error);
         Assert (not Jsonlib.Errors.Failed (Error), "current project remains valid JSON");
         Node := Document.Member (Document.Root, "onboarding_history_note");
         Assert (D.Is_Present (Node) and then Document.Kind (Node) = D.String_Value,
                 "assessment refresh erased existing onboarding history metadata");
         Assert (Document.As_String (Node) = Note, "assessment refresh changed retained history metadata");
         Node := Document.Member (Document.Root, "last_assessment_run");
         Assert (Document.As_Integer (Node) = 42, "new assessment observation is retained with existing metadata");
      end Read_And_Check;
   begin
      S.Open (Store, Path, True, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "create isolated real coordinator database");
      S.Records.Save (Store, Observation, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "save initial project observation");
      S.List (Store, S.Project_Record, Rows, 10, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Natural (Rows.Length) = 1,
              "initial project record is unique");
      Row := Rows.First_Element;
      Key := Row.Entity_Key;
      declare
         Text : constant String := To_String (Row.Payload);
      begin
         Row.Payload := To_Unbounded_String
           (Text (Text'First .. Text'Last - 1) & ",""onboarding_history_note"":""" & Note & """}");
      end;
      S.Put_Current (Store, Row, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "retain explicit synthetic onboarding history note");
      Observation.Last_Assessment_Run := 42;
      Observation.Last_Source_Fingerprint := To_Unbounded_String ("source-after");
      S.Records.Save (Store, Observation, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "refresh project assessment through owning API");
      Read_And_Check;
      S.Records.Save (Store, Observation, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "replay the same observation");
      Read_And_Check;
      S.Close (Store, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "close updated coordinator database");
      S.Open (Store, Path, False, Result, Require_Existing => True);
      Assert (Result.Kind = Quality_Manager.Results.Success, "reopen existing coordinator database read-only");
      Read_And_Check;
      S.Close (Store, Result);
   end Preserve_Metadata;

   procedure Bound_Authority (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Global : P.Policy_Set := P.Initial_Maximum;
      Project : P.Policy_Set;
      Effective : P.Policy_Set;
   begin
      Project.Digest := To_Unbounded_String ("synthetic-project-request");
      Project.Permissions := [others => P.Allowed];
      for Action in P.Action_Kind loop
         Global.Permissions (Action) := P.Permission'Val (P.Action_Kind'Pos (Action) mod 3);
      end loop;
      Effective := P.Intersect (Global, Project);
      for Action in P.Action_Kind loop
         Assert (Effective.Permissions (Action) = Global.Permissions (Action),
                 "project request must preserve the global ceiling for " & P.Action_Kind'Image (Action));
      end loop;
      Project.Permissions := [others => P.Denied];
      Effective := P.Intersect (Global, Project);
      for Action in P.Action_Kind loop
         Assert (Effective.Permissions (Action) = P.Denied,
                 "project restriction must remain effective for " & P.Action_Kind'Image (Action));
      end loop;
   end Bound_Authority;

   procedure Default_Observation (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Options : constant Quality_Manager.Config.Settings := Quality_Manager.Config.Defaults;
   begin
      Assert (Options.Production.Onboarding_Mode = Quality_Manager.Config.Observe,
              "onboarding defaults to observation");
      Assert (Options.Production.Global_Mode = Quality_Manager.Config.Observe,
              "default global ceiling grants no execution");
      Assert (not Options.Production.Validated and then Options.Dry_Run,
              "defaults are not validated production authorization");
   end Default_Observation;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Tests : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Tests.Add_Test (Caller.Create ("observation preserves onboarding metadata", Preserve_Metadata'Access));
      Tests.Add_Test (Caller.Create ("project policy cannot enlarge global authority", Bound_Authority'Access));
      Tests.Add_Test (Caller.Create ("observe is the safe onboarding default", Default_Observation'Access));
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
end QM_Project_Policy_Regression_Tests;
