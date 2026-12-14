separate (Quality_Manager_Test_Suite)
procedure Test_Source_Inventories (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package N renames Quality_Manager.Integrations.Runner;
   package V renames N.Source_Inventories;
   package C renames Quality_Manager.Candidates;
   package P renames Quality_Manager.Protection;
   package D renames Jsonlib.Documents;
   use Quality_Manager.Results;
   type Mutation is
     (Normal, Header_Version, Header_Kind, Header_Candidate, Header_Project, Header_Root, Header_Extra,
      Header_Duplicate, Owner_Project, Owner_Task, Owner_Generation, Owner_Workspace, Owner_Invocation, Owner_Extra,
      Original_Digest, Proposed_Digest, Original_Empty, Proposed_Empty, Inventory_Extra, Files_Kind,
      File_Path, File_Hash, File_Size_Negative, File_Size_Large, File_Mask_Negative, File_Mask_Large,
      File_Size_Kind, File_Mask_Kind, File_Extra, File_Duplicate, File_Unsorted, Malformed, Empty, Negative);
   Directory : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-source-inventories-");
   Program : constant String := Ada.Directories.Full_Name ("bin/qm_source_inventories_fixture");
   Candidate : C.Evidence :=
     (Work_Id => To_Unbounded_String ("work:source-capture"), Work_Digest => To_Unbounded_String ([1 .. 64 => 'a']),
      Native =>
        (Project_Id => To_Unbounded_String ("native-project"), Task_Id => To_Unbounded_String ("TASK-001"),
         Task_Revision => To_Unbounded_String ("revision"), Operation_Id => To_Unbounded_String ("operation"),
         Source_Fingerprint => To_Unbounded_String ("native-source"),
         Execution_Policy => To_Unbounded_String ("policy"),
         Generation => 7, Workspace_Id => To_Unbounded_String ("WS-000007"),
         Invocation_Id => To_Unbounded_String ("INV-000007")),
      Candidate_Id => To_Unbounded_String ([1 .. 64 => 'b']),
      Manifest_Digest => To_Unbounded_String ([1 .. 64 => 'c']),
      Request_Digest => To_Unbounded_String ([1 .. 64 => 'd']),
      Candidate_Source => To_Unbounded_String ("candidate-source"), Assessment_Run => 2,
      Preliminary_Report => To_Unbounded_String ("preliminary-candidate-sha256-v1:" & [1 .. 64 => 'e']),
      Target_Satisfied => True, others => <>);
   Runner : N.Adapter;
   Report : V.Report;
   Result : Operation_Result;
   First : Unbounded_String;

   procedure Write (Name, Raw : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Directory & '/' & Name);
      Ada.Text_IO.Put (File, Raw);
      Ada.Text_IO.Close (File);
   end Write;

   function Response (Mode : Mutation) return String is
      Doc : D.Document;
      Top : constant D.Node := Doc.New_Object;
      Owner : constant D.Node := Doc.New_Object;
      Before, After : D.Node;
      Files, File_Data : D.Node;

      procedure Text (Into : D.Node; Name, Value : String) is
      begin
         Doc.Set_Member (Into, Name, Doc.New_String (Value));
      end Text;

      procedure Number (Into : D.Node; Name : String; Value : Long_Long_Integer) is
      begin
         Doc.Set_Member (Into, Name, Doc.New_Integer (Value));
      end Number;

      function Inventory (Digest : String; Bits : Natural) return D.Node is
         Value : constant D.Node := Doc.New_Object;
         Entries : constant D.Node := Doc.New_Array;
         File_Value : constant D.Node := Doc.New_Object;
      begin
         Text (Value, "digest", Digest);
         Text (File_Value, "path", "src/main.adb");
         Text (File_Value, "sha256", [1 .. 64 => 'e']);
         Number (File_Value, "bytes", 1);
         Number (File_Value, "executable_bits", Long_Long_Integer (Bits));
         Doc.Append (Entries, File_Value);
         Doc.Insert (Value, "files", Entries);
         return Value;
      end Inventory;

      procedure Mutate_Header is
      begin
         case Mode is
            when Header_Version => Number (Top, "schema_version", 2);
            when Header_Kind => Text (Top, "kind", "unknown");
            when Header_Candidate => Text (Top, "candidate_id", [1 .. 64 => 'f']);
            when Header_Project => Text (Top, "project_directory", "/another-project");
            when Header_Root => Text (Top, "candidate_source_root", "");
            when Header_Extra => Text (Top, "passed", "true");
            when Header_Duplicate => Doc.Insert (Top, "candidate_id", Doc.New_String ([1 .. 64 => 'b']));
            when others => null;
         end case;
      end Mutate_Header;

      procedure Mutate_Owner is
      begin
         case Mode is
            when Owner_Project => Text (Owner, "project_id", "substituted");
            when Owner_Task => Text (Owner, "task_id", "substituted");
            when Owner_Generation => Text (Owner, "generation", "8");
            when Owner_Workspace => Text (Owner, "workspace_id", "substituted");
            when Owner_Invocation => Text (Owner, "invocation_id", "substituted");
            when Owner_Extra => Text (Owner, "passed", "true");
            when others => null;
         end case;
      end Mutate_Owner;

      procedure Mutate_Inventory is
      begin
         case Mode is
            when Original_Digest => Text (Before, "digest", "not-sha256");
            when Proposed_Digest => Text (After, "digest", "not-sha256");
            when Original_Empty => Doc.Set_Member (Before, "files", Doc.New_Array);
            when Proposed_Empty => Doc.Set_Member (After, "files", Doc.New_Array);
            when Inventory_Extra => Text (After, "complete", "true");
            when Files_Kind => Doc.Set_Member (After, "files", Doc.New_Object);
            when others => null;
         end case;
      end Mutate_Inventory;

      procedure Mutate_File is
      begin
         case Mode is
            when File_Path => Text (File_Data, "path", "../outside");
            when File_Hash => Text (File_Data, "sha256", "short");
            when File_Size_Negative => Number (File_Data, "bytes", -1);
            when File_Size_Large => Number (File_Data, "bytes", 268_435_457);
            when File_Mask_Negative => Number (File_Data, "executable_bits", -1);
            when File_Mask_Large => Number (File_Data, "executable_bits", 8#777#);
            when File_Size_Kind => Text (File_Data, "bytes", "1");
            when File_Mask_Kind => Doc.Set_Member (File_Data, "executable_bits", Doc.New_Boolean (True));
            when File_Extra => Text (File_Data, "executable", "true");
            when File_Duplicate => Doc.Append (Files, File_Data);
            when File_Unsorted =>
               Doc.Append (Files, Doc.New_Object);
               Text (Doc.Element (Files, 2), "path", "a");
               Text (Doc.Element (Files, 2), "sha256", [1 .. 64 => 'e']);
               Number (Doc.Element (Files, 2), "bytes", 0);
               Number (Doc.Element (Files, 2), "executable_bits", 0);
            when others => null;
         end case;
      end Mutate_File;
   begin
      Doc.Set_Root (Top);
      Number (Top, "schema_version", 1);
      Text (Top, "kind", "native-source-inventories-v1");
      Text (Top, "project_directory", "/project");
      Text (Top, "candidate_id", To_String (Candidate.Candidate_Id));
      Text (Top, "candidate_source_root", "/project/.model_runner/export/source");
      Text (Owner, "project_id", To_String (Candidate.Native.Project_Id));
      Text (Owner, "task_id", To_String (Candidate.Native.Task_Id));
      Text (Owner, "generation", "7");
      Text (Owner, "workspace_id", To_String (Candidate.Native.Workspace_Id));
      Text (Owner, "invocation_id", To_String (Candidate.Native.Invocation_Id));
      Doc.Insert (Top, "execution", Owner);
      Before := Inventory ([1 .. 64 => 'a'], 8#111#);
      After := Inventory ([1 .. 64 => 'b'], 8#110#);
      Doc.Insert (Top, "original", Before);
      Doc.Insert (Top, "proposed", After);
      Files := Doc.Member (After, "files");
      File_Data := Doc.Element (Files, 1);
      Mutate_Header;
      Mutate_Owner;
      Mutate_Inventory;
      Mutate_File;
      if Mode = Malformed then return "{";
      elsif Mode = Empty then return "";
      else return Jsonlib.Serializers.To_String (Doc);
      end if;
   end Response;

   procedure No_Partial_Value is
      Rejected : Boolean := False;
   begin
      Assert (not V.Is_Present (Report) and then V.Payload (Report) = "", "partial source evidence survived refusal");
      begin
         declare
            Value : constant P.Inventory := V.Original (Report);
            pragma Unreferenced (Value);
         begin
            null;
         end;
      exception
         when Constraint_Error => Rejected := True;
      end;
      Assert (Rejected, "absent original inventory was readable");
   end No_Partial_Value;

   procedure Check (Mode : Mutation; Succeeds : Boolean := False) is
   begin
      Write ("reply.json", Response (Mode));
      Write ("mode.txt", (if Mode = Negative then "negative" else "normal"));
      V.Inspect (Runner, Program, "/project", "original-aq", Candidate, Report, Result);
      Assert ((Result.Kind = Success) = Succeeds, "native inventory " & Mode'Image & ": " & Message (Result));
      if not Succeeds then No_Partial_Value; end if;
   end Check;

   procedure Check_Bindings is
      Before : constant P.Inventory := V.Original (Report);
      After : constant P.Inventory := V.Proposed (Report);
   begin
      Assert (Before.Version = 2 and then After.Version = 2, "native normalization lost inventory version");
      Assert (Before.Source_Identity = "original-aq" and then After.Source_Identity = Candidate.Candidate_Source,
              "native normalization substituted AQ source roles");
      Assert (After.Manifest_Digest = Candidate.Manifest_Digest, "native digest was relabelled as the AQ manifest");
      Assert (V.Native_Source_Digest (Report, True) = [1 .. 64 => 'a']
              and then V.Native_Source_Digest (Report, False) = [1 .. 64 => 'b'], "native digest roles were lost");
      Assert (Before.Files.First_Element.Executable_Bits = 8#111#
              and then After.Files.First_Element.Executable_Bits = 8#110#,
              "normalization collapsed individual executable bits to a Boolean");
      Assert (V.Candidate_Root (Report) = "/project/.model_runner/export/source"
              and then V.Identity (Report)'Length = 64, "native source root or evidence identity is missing");
   end Check_Bindings;
begin
   No_Partial_Value;
   N.Initialize (Runner, "unused", Directory);
   Check (Normal, True);
   Check_Bindings;
   First := To_Unbounded_String (V.Identity (Report));
   Check (Normal, True);
   Assert (V.Identity (Report) = First, "exact native source replay changed immutable evidence");
   for Mode in Mutation'Succ (Normal) .. Mutation'Last loop Check (Mode); end loop;
   Ada.Directories.Delete_File (Directory & "/called.txt");
   V.Inspect (Runner, "", "/project", "original-aq", Candidate, Report, Result);
   Assert (Result.Kind = Not_Ready, "unconfigured native source adapter was accepted");
   No_Partial_Value;
   V.Inspect (Runner, Program, "/project", "", Candidate, Report, Result);
   Assert (Result.Kind = Invalid_Request, "missing original AQ source was accepted");
   V.Inspect (Runner, Program, "/project" & ASCII.NUL, "original-aq", Candidate, Report, Result);
   Assert (Result.Kind = Invalid_Request, "control bytes in a project path invoked the owner");
   Candidate.Version := 2;
   V.Inspect (Runner, Program, "/project", "original-aq", Candidate, Report, Result);
   Assert (Result.Kind = Incompatible_Contract, "unsupported candidate contract invoked the owner");
   No_Partial_Value;
   Assert (not Ada.Directories.Exists (Directory & "/called.txt"), "invalid inputs invoked the native producer");
   Ada.Directories.Delete_Tree (Directory);
end Test_Source_Inventories;
