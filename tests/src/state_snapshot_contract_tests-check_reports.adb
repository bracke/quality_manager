with Quality_Manager.Storage.Portfolio.Reports;
with Quality_Manager.CLI;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;

separate (State_Snapshot_Contract_Tests)
procedure Check_Reports (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package G renames C.Portfolio;
   package Args renames Quality_Manager.CLI.Argument_Vectors;
   function S (V : Unbounded_String) return String renames To_String;
   function Has (Data, Token : String) return Boolean is (Ada.Strings.Fixed.Index (Data, Token) > 0);
   procedure Write (Path, Data : String) renames Project_Tools.Files.Write_Raw_File;
   Root : constant String := T.Fresh_Temp_Dir ("dependency-reports");
   Project : constant String := Root & "/project";
   Extra : constant String := Project & "/tests";
   LF : constant Character := ASCII.LF;
   Lock : constant String := "[solution]" & LF & "[solution.context]" & LF & "solved = true" & LF;
   Paths, Identities : Texts;
   Registry : A.Store;
   Id : Positive;
   Before : Unbounded_String;
   function Base (Action : String; Gen : String := "1") return Args.Vector is
     ([Action, "--database", S (Paths (Coordinator)), "--coordinator", S (Identities (Coordinator)),
       "--assessment", S (Identities (Assessment)), "--generation", Gen]);
   function Options (V : Args.Vector) return Args.Vector is (V);
   function Refresh (Gen : String) return Args.Vector is
     (Args."&" (Base ("refresh", Gen), Options(["--registry", S (Paths (Assessment)),
       "--context", Ada.Strings.Fixed.Trim (Id'Image, Ada.Strings.Both), "TEST", Extra])));
   procedure Test (V : Args.Vector; Expected : String := "") is
      Report : Unbounded_String;
      Document : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
   begin
      Report := To_Unbounded_String (G.Reports.Run (V));
      Jsonlib.Parsers.Parse (S (Report), Document, Error,
                             (Max_Depth => 32, Max_Length => 1_048_576,
                              Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Assert (Expected /= "" and then not Jsonlib.Errors.Failed (Error)
              and then Has (S (Report), Expected) and then Has (S (Report), """integration_authorized"":false"),
              "unexpected dependency response for " & V.First_Element);
   exception
      when E : G.Unavailable =>
         Assert (Expected = "", "report unexpectedly rejected " & Ada.Exceptions.Exception_Message (E));
   end Test;
   procedure Run_CLI is
      Bin : constant String := Ada.Directories.Containing_Directory (Ada.Command_Line.Command_Name) & "/../../bin/";
      Output : constant String := Root & "/report.json";
      Arguments : Hostkit.String_Vectors.Vector;
      Outcome : Hostkit.Process.Process_Outcome;
   begin
      Arguments.Append (To_Unbounded_String ("dependencies"));
      for Arg of Base ("graph") loop Arguments.Append (To_Unbounded_String (Arg)); end loop;
      Outcome := Hostkit.Process.Run_Captured
        (Bin & "quality-manager", Arguments, Stdout_Path => Output, Timeout_Ms => 30_000);
      Assert (Outcome.Started and then not Outcome.Timed_Out and then Outcome.Exit_Status = 0
              and then Has (Project_Tools.Files.Read_Raw_File (Output), """components"":["),
              "build quality_manager.gpr and tools/portfolio_sdk.gpr before running dependency CLI tests");
   end Run_CLI;
   use type Args.Vector;
begin
   Create (Root, Paths, Identities);
   Ada.Directories.Create_Path (Project & "/alire");
   Ada.Directories.Create_Path (Extra & "/alire");
   Write (Project & "/alire.toml", "name = ""producer""" & LF & "version = ""1.0.0""" & LF);
   Write (Project & "/alire/alire.lock", Lock);
   Write (Extra & "/alire.toml", "name = ""checks""" & LF & "version = ""1.0.0""" & LF);
   Write (Extra & "/alire/alire.lock", Lock & "[[solution.state]]" & LF & "crate = ""external""" & LF
          & "transitivity = ""direct""" & LF & "versions = ""*""" & LF & "fulfilment = ""solved""" & LF
          & "[solution.state.release]" & LF & "name = ""external""" & LF & "version = ""1.0.0""" & LF
          & "[solution.state.release.origin]" & LF & "url = ""https://example.invalid/lib.tar""" & LF
          & "hashes = [""sha256:" & String'[1 .. 64 => 'a'] & """]" & LF);
   A.Open (Registry, S (Paths (Assessment)));
   Id := Ada_Quality.Storage.Registry.Add_Project (Registry, Project);
   A.Close (Registry);
   Test (Base ("graph"));
   Test (Refresh ("2"));
   Test (Refresh ("1"), """node_count"":2");
   Test (Refresh ("1"), """generation"":1");
   Run_CLI;
   Before := To_Unbounded_String (Digest (Root));
   Test (Base ("show") & Options(["--project", Ada.Strings.Fixed.Trim (Id'Image, Ada.Strings.Both)]),
         """scope"":""TEST""");
   Test (Base ("graph") & Options(["--format", "json"]), """mutable"":false");
   Test (Base ("show") & Options(["--project", "999"]));
   Test (Base ("graph", "01"));
   Test (Base ("graph", "2"));
   Test (Base ("graph") & Options(["--generation", "1"]));
   Test (Base ("unknown"));
   Test (Base ("verify"));
   Test (Base ("impact") & Options(["--registry", S (Paths (Assessment)), "--work", "missing",
                                         "--candidate", String'(1 .. 64 => '0')]));
   declare
      Wrong : Args.Vector := Base ("graph");
   begin
      Wrong.Replace_Element (7, "foreign-registry");
      Test (Wrong);
      Wrong := Base ("graph");
      Wrong.Replace_Element (5, "foreign-coordinator");
      Test (Wrong);
   end;
   Assert (Digest (Root) = Before, "reporting mutated owner or coordinator files");
   Write (Project & "/src.adb", "drift");
   Test (Refresh ("1"));
   Test (Refresh ("2"), """generation"":2");
   Test (Base ("graph"), """stored_head"":false");
   Ada.Directories.Delete_Tree (Root);
end Check_Reports;
