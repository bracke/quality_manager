with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;

--  Explicit simulated owner contracts. No database or project registry is opened by this fixture.
procedure QM_Discovery_Fixture is
   Scenario, Command : Unbounded_String;
   Read_Only : Boolean := False;
   Marker : constant String := "/tmp/qm-b05-discovery-change-marker";
   Identity : constant String := "123e4567-e89b-12d3-a456-426614174000";
begin
   for Index in 1 .. Ada.Command_Line.Argument_Count loop
      if Ada.Command_Line.Argument (Index) = "--database" then
         Scenario := To_Unbounded_String (Ada.Command_Line.Argument (Index + 1));
      end if;
      Read_Only := Read_Only or else Ada.Command_Line.Argument (Index) = "--read-only";
      Append (Command, Ada.Command_Line.Argument (Index) & " ");
   end loop;
   if Ada.Strings.Fixed.Index (To_String (Command), "database stats") > 0 then
      Ada.Text_IO.Put ("{""schema_version"":2,""kind"":""database-statistics"",""database_identity"":"""
                       & (if To_String (Scenario) = "identity-changed" and then Ada.Directories.Exists (Marker)
                          then "123e4567-e89b-12d3-a456-426614174001" else Identity) & """}");
   elsif Ada.Strings.Fixed.Index (To_String (Command), "project discover") > 0 then
      if not Read_Only or else To_String (Scenario) = "unsupported" then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         return;
      end if;
      if To_String (Scenario) in "inventory-changed" | "identity-changed" then
         declare
            File : Ada.Text_IO.File_Type;
         begin
            Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Marker);
            Ada.Text_IO.Put (File, "changed");
            Ada.Text_IO.Close (File);
         end;
      end if;
      Ada.Text_IO.Put
        ("{""schema_version"":" & (if To_String (Scenario) = "schema" then "2" else "1")
         & ",""kind"":""project-discovery"",""projects"":[ "
         & "{""path"":""/portfolio/enabled"",""project_id"":7,""status"":""registered""},"
         & "{""path"":""/portfolio/disabled"",""project_id"":8,""status"":""registered""},"
         & "{""path"":""/portfolio/new"",""project_id"":"
         & (if To_String (Scenario) = "unregistered-id" then "9" else "0")
         & ",""status"":""found""}"
         & (if To_String (Scenario) = "missing-project" then
              ",{""path"":""/portfolio/missing"",""project_id"":9,""status"":""missing""}" else "")
         & "]}");
   else
      Ada.Text_IO.Put
        ("{""schema_version"":1,""kind"":""project-list"",""page"":{""offset"":0,""limit"":3,""total"":"
         & (if To_String (Scenario) in "partial-page" | "missing-project" then "3" else "2")
         & "},""projects"":[ "
         & "{""id"":7,""path"":""/portfolio/"
         & (if To_String (Scenario) = "path-mismatch" then "wrong" else "enabled")
         & """,""enabled"":"
         & (if To_String (Scenario) = "inventory-changed" and then Ada.Directories.Exists (Marker)
            then "false" else "true") & ",""removed"":false},"
         & (if To_String (Scenario) = "late-invalid" then "{""id"":8}"
            elsif To_String (Scenario) = "duplicate" then
              "{""id"":7,""path"":""/portfolio/other"",""enabled"":true,""removed"":false}"
            elsif To_String (Scenario) = "missing-eligibility" then
              "{""id"":8,""path"":""/portfolio/disabled"",""removed"":false}"
            else "{""id"":8,""path"":""/portfolio/disabled"",""enabled"":false,""removed"":false}")
         & (if To_String (Scenario) = "missing-project" then
              ",{""id"":9,""path"":""/portfolio/missing"",""enabled"":true,""removed"":false}" else "")
         & "]}");
   end if;
end QM_Discovery_Fixture;
