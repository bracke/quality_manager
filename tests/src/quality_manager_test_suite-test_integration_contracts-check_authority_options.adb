separate (Quality_Manager_Test_Suite.Test_Integration_Contracts)
procedure Check_Authority_Options is
   package CLI renames Quality_Manager.CLI;
   Args : CLI.Argument_Vectors.Vector;
   Options : CLI.Options;
   Valid : constant CLI.Argument_Vectors.Vector :=
     ["authorize-integration", "--database", "/tmp/existing.database", "--request", "/tmp/request.json",
      "--format", "json"];

   procedure Parse (Expected : Result_Kind := Invalid_Request) is
   begin
      CLI.Parse (Args, Options, Result);
      Assert (Result.Kind = Expected, "authority option scope: " & Result.Kind'Image & " " & Message (Result));
   end Parse;
begin
   Args := Valid;
   Parse (Success);
   Assert (not Options.Config_Explicit and then Options.Command = CLI.Authorize_Integration_Command,
           "authority has no implicit project configuration");
   for Flag of CLI.Argument_Vectors.Vector'(["--dry-run", "--once", "operand"]) loop
      Args := Valid;
      Args.Append (Flag);
      Parse;
   end loop;
   for Flag of CLI.Argument_Vectors.Vector'(["--config", "--project", "--database", "--request"]) loop
      Args := Valid;
      Args.Append (Flag);
      Args.Append ("/tmp/unrelated");
      Parse;
   end loop;
   Args := Valid;
   Args.Replace_Element (7, "terminal");
   Parse;
   for Position of CLI.Argument_Vectors.Vector'(["relative", "", "bad" & ASCII.LF & "path"]) loop
      Args := Valid;
      Args.Replace_Element (3, Position);
      Parse;
   end loop;
   Args := ["authorize-integration", "--database"];
   Parse;
   Args := ["authorize-integration", "--database", "/tmp/existing.database", "--format", "json"];
   Parse;
   Args := ["authorize-integration", "--request", "/tmp/request.json", "--format", "json"];
   Parse;
   Args := ["doctor", "--database", "/tmp/existing.database"];
   Parse;
   Args := ["doctor", "--request", "/tmp/request.json"];
   Parse;
end Check_Authority_Options;
