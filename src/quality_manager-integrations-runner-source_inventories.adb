with Ada.Strings.Fixed;
with Interfaces;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Identities;
with Quality_Manager.Model;

package body Quality_Manager.Integrations.Runner.Source_Inventories is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;
   use type Jsonlib.Documents.Value_Kind;
   package C renames Quality_Manager.Candidates;
   package P renames Quality_Manager.Protection;
   package D renames Jsonlib.Documents;
   package I renames Quality_Manager.Identities;
   Maximum_Bytes : constant := 16 * 1_024 * 1_024;
   Maximum_File_Bytes : constant := 256 * 1_024 * 1_024;
   Maximum_Total_Bytes : constant Interfaces.Unsigned_64 := 1_024 * 1_024 * 1_024;
   type Words is array (Positive range <>) of Unbounded_String;

   function Safe_Text (Value : String; Limit : Positive) return Boolean is
     (Value'Length in 1 .. Limit and then (for all Byte of Value => Byte >= ' ' and then Byte /= ASCII.DEL));

   function SHA256 (Value : String) return Boolean is
     (Value'Length = 64 and then (for all Byte of Value => Byte in '0' .. '9' | 'a' .. 'f'));

   function Field (Doc : D.Document; Root : D.Node; Name : String; Kind : D.Value_Kind) return D.Node is
      Value : constant D.Node := Doc.Member (Root, Name);
   begin
      if not D.Is_Present (Value) or else Doc.Kind (Value) /= Kind then raise Constraint_Error; end if;
      return Value;
   end Field;

   function Text (Doc : D.Document; Root : D.Node; Name : String; Limit : Positive := 1_024) return String is
      Value : constant String := Doc.As_String (Field (Doc, Root, Name, D.String_Value));
   begin
      if not Safe_Text (Value, Limit) then raise Constraint_Error; end if;
      return Value;
   end Text;

   function Number (Doc : D.Document; Root : D.Node; Name : String; Limit : Natural) return Natural is
      Value : constant Long_Long_Integer := Doc.As_Integer (Field (Doc, Root, Name, D.Integer_Value));
   begin
      if Value < 0 or else Value > Long_Long_Integer (Limit) then raise Constraint_Error; end if;
      return Natural (Value);
   end Number;

   function Native_Digest (Doc : D.Document; Root : D.Node) return String is
      Value : constant String := Text (Doc, Root, "digest");
   begin
      if not SHA256 (Value) then raise Constraint_Error; end if;
      return Value;
   end Native_Digest;

   function Read_File (Doc : D.Document; Node : D.Node) return P.File_Entry is
      Value : P.File_Entry;
   begin
      if Doc.Kind (Node) /= D.Object_Value or else Doc.Length (Node) /= 4 then raise Constraint_Error; end if;
      Value.Path := To_Unbounded_String (Text (Doc, Node, "path", 4_096));
      Value.SHA256 := To_Unbounded_String (Text (Doc, Node, "sha256"));
      Value.Size := Interfaces.Unsigned_64 (Number (Doc, Node, "bytes", Maximum_File_Bytes));
      Value.Executable_Bits := Number (Doc, Node, "executable_bits", 8#111#);
      Value.Executable := Value.Executable_Bits /= 0;
      return Value;
   end Read_File;

   function Read_Inventory
     (Doc : D.Document; Node : D.Node; Source : String; AQ_Manifest : String := "") return P.Inventory is
      Value : P.Inventory;
      Files : constant D.Node := Field (Doc, Node, "files", D.Array_Value);
      Digest : constant String := Native_Digest (Doc, Node);
      Total : Interfaces.Unsigned_64 := 0;
   begin
      if Doc.Length (Node) /= 2 or else Doc.Length (Files) not in 1 .. P.Maximum_Files then
         raise Constraint_Error;
      end if;
      Value.Version := 2;
      Value.Source_Identity := To_Unbounded_String (Source);
      Value.Manifest_Digest := To_Unbounded_String (if AQ_Manifest = "" then Digest else AQ_Manifest);
      for Index in 1 .. Doc.Length (Files) loop
         declare
            File_Data : constant P.File_Entry := Read_File (Doc, Doc.Element (Files, Index));
         begin
            if Total > Maximum_Total_Bytes - File_Data.Size then raise Constraint_Error; end if;
            Total := Total + File_Data.Size;
            Value.Files.Append (File_Data);
         end;
      end loop;
      if P.Validate (Value).Kind /= Success then raise Constraint_Error; end if;
      return Value;
   end Read_Inventory;

   procedure Check_Execution (Doc : D.Document; Candidate : C.Evidence) is
      Owner : constant D.Node := Field (Doc, Doc.Root, "execution", D.Object_Value);
      Generation : constant String := Ada.Strings.Fixed.Trim (Candidate.Native.Generation'Image, Ada.Strings.Both);
   begin
      if Doc.Length (Owner) /= 5
        or else Text (Doc, Owner, "project_id") /= To_String (Candidate.Native.Project_Id)
        or else Text (Doc, Owner, "task_id") /= To_String (Candidate.Native.Task_Id)
        or else Text (Doc, Owner, "generation") /= Generation
        or else Text (Doc, Owner, "workspace_id") /= To_String (Candidate.Native.Workspace_Id)
        or else Text (Doc, Owner, "invocation_id") /= To_String (Candidate.Native.Invocation_Id)
      then raise Constraint_Error; end if;
   end Check_Execution;

   procedure Decode
     (Raw, Project_Path, Original_Quality_Source : String; Candidate : C.Evidence; Value : out Report) is
      Doc : D.Document;
      Error : Jsonlib.Errors.Error_Info;
      Before, After : D.Node;
   begin
      Jsonlib.Parsers.Parse
        (Raw, Doc, Error,
         (Max_Depth => 6, Max_Length => Maximum_Bytes, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      if Jsonlib.Errors.Failed (Error) or else Doc.Kind (Doc.Root) /= D.Object_Value
        or else Doc.Length (Doc.Root) /= 8
        or else Number (Doc, Doc.Root, "schema_version", 1) /= 1
        or else Text (Doc, Doc.Root, "kind") /= "native-source-inventories-v1"
        or else Text (Doc, Doc.Root, "project_directory", 4_096) /= Project_Path
        or else Text (Doc, Doc.Root, "candidate_id") /= To_String (Candidate.Candidate_Id)
      then raise Constraint_Error; end if;
      Check_Execution (Doc, Candidate);
      Before := Field (Doc, Doc.Root, "original", D.Object_Value);
      After := Field (Doc, Doc.Root, "proposed", D.Object_Value);
      Value.Source_Root := To_Unbounded_String (Text (Doc, Doc.Root, "candidate_source_root", 4_096));
      if Element (Value.Source_Root, 1) /= '/' then raise Constraint_Error; end if;
      Value.Before_SHA256 := To_Unbounded_String (Native_Digest (Doc, Before));
      Value.After_SHA256 := To_Unbounded_String (Native_Digest (Doc, After));
      Value.Baseline := Read_Inventory (Doc, Before, Original_Quality_Source);
      Value.Candidate_Files := Read_Inventory
        (Doc, After, To_String (Candidate.Candidate_Source), To_String (Candidate.Manifest_Digest));
      Value.JSON := To_Unbounded_String (Raw);
      Value.Digest := To_Unbounded_String (I.Canonical_Digest
        ([I.Text_Value ("qm-native-source-inventories-v1"), I.Text_Value (Raw),
          I.Text_Value (C.Qualification_Binding (Candidate)), I.Text_Value (Original_Quality_Source)]));
      Value.Present := True;
   end Decode;

   procedure Capture
     (Item : Adapter; Owner_Executable, Project_Path, Original_Quality_Source : String;
      Candidate : C.Evidence; Value : out Report; Result : out Operation_Result; Before_Assessment : Boolean) is
      Arguments : Processes.String_Vectors.Vector;
      Reply : JSON_CLI.Response;
   begin
      Value := (others => <>);
      Result := C.Validate
        (Candidate, (if Before_Assessment then Quality_Manager.Model.Candidate_Assessing
                     else Quality_Manager.Model.Candidate_Verifying));
      if Result.Kind /= Success then return; end if;
      if not Safe_Text (Project_Path, 4_096) or else Project_Path (Project_Path'First) /= '/'
        or else not Safe_Text (Original_Quality_Source, 1_024)
      then
         Result := Make_Result (Invalid_Request, "invalid source inventory subject", "qm.source-inventory.input");
         return;
      elsif Owner_Executable = "" then
         Result := Make_Result (Not_Ready, "native source inventory SDK is not configured", "qm.source-inventory.sdk");
         return;
      elsif not Safe_Text (Owner_Executable, 4_096) then
         Result := Make_Result (Invalid_Request, "invalid source SDK executable", "qm.source-inventory.executable");
         return;
      end if;
      for Word of Words'[To_Unbounded_String ("--project"), To_Unbounded_String (Project_Path),
                   To_Unbounded_String ("--candidate"), Candidate.Candidate_Id,
                   To_Unbounded_String ("--format"), To_Unbounded_String ("json")]
      loop
         Arguments.Append (Word);
      end loop;
      JSON_CLI.Execute
        (Executable => Owner_Executable, Arguments => Arguments,
         Working_Directory => To_String (Item.Working_Directory), Environment => Item.Environment,
         Contract => JSON_CLI.Model_Runner_Contract, Schema_Version => 1, Timeout_Seconds => 60,
         Output_Limit => Maximum_Bytes, Result => Reply,
         Discriminator_Name => "kind", Discriminator_Value => "native-source-inventories-v1");
      Result := Reply.Status;
      if Result.Kind /= Success then return; end if;
      Decode (To_String (Reply.Document), Project_Path, Original_Quality_Source, Candidate, Value);
      Result := Make_Result (Success);
   exception
      when Constraint_Error =>
         Value := (others => <>);
         Result := Make_Result
           (Integrity_Error, "native source inventory is incomplete or substituted", "qm.source-inventory.evidence");
   end Capture;

   procedure Inspect
     (Item : Adapter; Owner_Executable, Project_Path, Original_Quality_Source : String;
      Candidate : C.Evidence; Value : out Report; Result : out Operation_Result) is
   begin
      Capture (Item, Owner_Executable, Project_Path, Original_Quality_Source, Candidate, Value, Result, False);
   end Inspect;

   procedure Preflight
     (Item : Adapter; Owner_Executable, Project_Path, Original_Quality_Source : String;
      Candidate : C.Evidence;
      Original_Files, Candidate_Files : out Quality_Manager.Protection.Inventory; Result : out Operation_Result) is
      Value : Report;
   begin
      Capture (Item, Owner_Executable, Project_Path, Original_Quality_Source, Candidate, Value, Result, True);
      Original_Files := Value.Baseline;
      Candidate_Files := Value.Candidate_Files;
   end Preflight;

   function Is_Present (Value : Report) return Boolean is (Value.Present);
   function Payload (Value : Report) return String is (To_String (Value.JSON));

   procedure Require_Present (Value : Report) is
   begin
      if not Value.Present then raise Constraint_Error with "native source report is absent"; end if;
   end Require_Present;

   function Original (Value : Report) return P.Inventory is
   begin
      Require_Present (Value);
      return Value.Baseline;
   end Original;

   function Proposed (Value : Report) return P.Inventory is
   begin
      Require_Present (Value);
      return Value.Candidate_Files;
   end Proposed;

   function Candidate_Root (Value : Report) return String is
   begin
      Require_Present (Value);
      return To_String (Value.Source_Root);
   end Candidate_Root;

   function Native_Source_Digest (Value : Report; Original_Source : Boolean) return String is
   begin
      Require_Present (Value);
      return To_String (if Original_Source then Value.Before_SHA256 else Value.After_SHA256);
   end Native_Source_Digest;

   function Identity (Value : Report) return String is
   begin
      Require_Present (Value);
      return To_String (Value.Digest);
   end Identity;
end Quality_Manager.Integrations.Runner.Source_Inventories;
