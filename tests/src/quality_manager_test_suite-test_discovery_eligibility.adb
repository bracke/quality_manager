with Ada.Containers;

separate (Quality_Manager_Test_Suite)
procedure Test_Discovery_Eligibility (Item : in out Fixture) is
   pragma Unreferenced (Item);
   use type Ada.Containers.Count_Type;
   package Q renames Quality_Manager.Integrations.Quality;
   Adapter : Q.Adapter;
   Projects : Q.Project_Vectors.Vector;
   Result : Quality_Manager.Results.Operation_Result;
   Identity : constant String := "123e4567-e89b-12d3-a456-426614174000";
   procedure Select_Case (Name : String) is
   begin
      if Ada.Directories.Exists ("/tmp/qm-b05-discovery-change-marker") then
         Ada.Directories.Delete_File ("/tmp/qm-b05-discovery-change-marker");
      end if;
      Q.Initialize (Adapter, "./bin/qm_discovery_fixture", Name, ".");
   end Select_Case;
begin
   Select_Case ("valid");
   Q.Discover_Eligible (Adapter, "/portfolio", Identity, Projects, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success and then Projects.Length = 1,
           "only discovered, registered and enabled owner projects are eligible");
   Assert (Projects.First_Element.Quality_Project_Id = 7
           and then To_String (Projects.First_Element.Canonical_Path) = "/portfolio/enabled"
           and then To_String (Projects.First_Element.Quality_Database_Id) = Identity,
           "observations retain exact authoritative project and database identities");
   Select_Case ("missing-project");
   Q.Discover_Eligible (Adapter, "/portfolio", Identity, Projects, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success and then Projects.Length = 1,
           "a known missing registered project is ineligible while discovered eligible projects remain");
   for Name of Quality_Manager.Integrations.Processes.String_Vectors.Vector'
     ([To_Unbounded_String ("schema"), To_Unbounded_String ("late-invalid"),
       To_Unbounded_String ("duplicate"), To_Unbounded_String ("path-mismatch"),
       To_Unbounded_String ("unsupported"), To_Unbounded_String ("missing-eligibility"),
       To_Unbounded_String ("unregistered-id"), To_Unbounded_String ("partial-page"),
       To_Unbounded_String ("inventory-changed"), To_Unbounded_String ("identity-changed")])
   loop
      Select_Case (To_String (Name));
      Q.Discover_Eligible (Adapter, "/portfolio", Identity, Projects, Result);
      Assert (Result.Kind /= Quality_Manager.Results.Success and then Projects.Is_Empty,
              "invalid or unsupported discovery refuses all observations: " & To_String (Name));
   end loop;
   Select_Case ("valid");
   Q.Discover_Eligible
     (Adapter, "/portfolio", "123e4567-e89b-12d3-a456-426614174001", Projects, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success and then Projects.Is_Empty,
           "mismatched independently selected database identity refuses");
   Q.Discover_Eligible (Adapter, "", Identity, Projects, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success and then Projects.Is_Empty,
           "empty discovery root refuses without implicit working-directory selection");
end Test_Discovery_Eligibility;
