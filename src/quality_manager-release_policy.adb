with Ada.Directories;
with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.IO_Exceptions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with Hostkit.FS;
with Hostkit.Regular_Files;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Identities;

package body Quality_Manager.Release_Policy is
   use type GNAT.OS_Lib.File_Descriptor;
   use type Jsonlib.Documents.Value_Kind;
   use Quality_Manager.Results;
   type Text_Array is array (Positive range <>) of Unbounded_String;
   package Path_Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);

   function Read_Regular_File (Path : String) return String is
      File : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Supported : Boolean;
      Buffer : String (1 .. 8 * 1_024);
      Text : Unbounded_String;
      Count : Integer;
   begin
      File := Hostkit.Regular_Files.Open_Read (Path, False, Supported);
      if not Supported or else File = GNAT.OS_Lib.Invalid_FD then
         raise Ada.IO_Exceptions.Data_Error;
      end if;
      loop
         Count := GNAT.OS_Lib.Read (File, Buffer'Address, Buffer'Length);
         if Count < 0 or else Count > 4 * 1_024 * 1_024 - Length (Text) then
            raise Ada.IO_Exceptions.Data_Error;
         end if;
         exit when Count = 0;
         Append (Text, Buffer (1 .. Count));
      end loop;
      GNAT.OS_Lib.Close (File);
      File := GNAT.OS_Lib.Invalid_FD;
      return To_String (Text);
   exception
      when others =>
         if File /= GNAT.OS_Lib.Invalid_FD then
            GNAT.OS_Lib.Close (File);
         end if;
         raise;
   end Read_Regular_File;

   function Safe_Relative_Path (Path : String) return Boolean is
      Start : Positive := Path'First;
   begin
      if Path = "" or else Path (Path'First) = '/' or else Path (Path'Last) = '/' then
         return False;
      end if;
      for Index in Path'Range loop
         if Path (Index) = '/' then
            if Path (Start .. Index - 1) in "" | "." | ".." | ".git" then
               return False;
            end if;
            Start := Index + 1;
         elsif Path (Index) < ' ' or else Path (Index) in '\' | ':' then
            return False;
         end if;
      end loop;
      return Path (Start .. Path'Last) not in "." | ".." | ".git";
   end Safe_Relative_Path;

   procedure Parse (Text : String; Doc : in out Jsonlib.Documents.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Text, Doc, Error, (Max_Depth => 32, Max_Length => 4 * 1_024 * 1_024,
                            Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      if Jsonlib.Errors.Failed (Error) or else Doc.Kind (Doc.Root) /= Jsonlib.Documents.Object_Value then
         raise Ada.IO_Exceptions.Data_Error;
      end if;
   end Parse;

   function Path_Field
     (Doc : Jsonlib.Documents.Document; Node : Jsonlib.Documents.Node; Name : String) return Unbounded_String is
      Path : constant String := Doc.As_String (Doc.Member (Node, Name));
   begin
      if not Safe_Relative_Path (Path) then
         raise Ada.IO_Exceptions.Data_Error;
      end if;
      return To_Unbounded_String (Path);
   end Path_Field;

   procedure Load (Root : String; Item : out Inventory; Result : out Operation_Result) is
      Text : Unbounded_String;
      Doc : Jsonlib.Documents.Document;
      Artifacts, Units : Jsonlib.Documents.Node;
      Required : Natural := 0;
      Artifact_Paths, Unit_Sources, Unit_Reports : Path_Sets.Set;
   begin
      Item := (others => <>);
      Text := To_Unbounded_String (Read_Regular_File (Root & "/" & File_Name));
      Parse (To_String (Text), Doc);
      if Doc.As_Integer (Doc.Member (Doc.Root, "schema_version")) /= 1
        or else Doc.Length (Doc.Root) /= (if Doc.Has_Member (Doc.Root, "limits") then 5 else 4)
      then
         raise Ada.IO_Exceptions.Data_Error;
      end if;
      if Doc.Has_Member (Doc.Root, "limits") then
         declare
            Limits : constant Jsonlib.Documents.Node := Doc.Member (Doc.Root, "limits");
            function Limit (Name : String; Maximum : Positive) return Positive is
               Value : constant Long_Long_Integer := Doc.As_Integer (Doc.Member (Limits, Name));
            begin
               if Value not in 1 .. Long_Long_Integer (Maximum) then raise Ada.IO_Exceptions.Data_Error; end if;
               return Positive (Value);
            end Limit;
         begin
            if Doc.Length (Limits) /= 5 then raise Ada.IO_Exceptions.Data_Error; end if;
            Item.Limits :=
              (Limit ("maximum_depth", 256), Limit ("maximum_files", 1_000_000),
               Limit ("maximum_path_bytes", 64 * 1_024 * 1_024),
               Limit ("maximum_manifest_bytes", 128 * 1_024 * 1_024),
               Limit ("maximum_hash_bytes", Positive'Last));
         end;
      end if;
      Item.Project := Path_Field (Doc, Doc.Root, "project");
      if not Ada.Directories.Exists (Root & "/" & To_String (Item.Project)) then
         raise Ada.IO_Exceptions.Data_Error;
      end if;
      Artifacts := Doc.Member (Doc.Root, "artifacts");
      Units := Doc.Member (Doc.Root, "proof_units");
      if Doc.Kind (Artifacts) /= Jsonlib.Documents.Array_Value
        or else Doc.Kind (Units) /= Jsonlib.Documents.Array_Value
      then
         raise Ada.IO_Exceptions.Data_Error;
      end if;
      if Doc.Length (Artifacts) > Item.Limits.Maximum_Files or else Doc.Length (Units) > Item.Limits.Maximum_Files then
         raise Inventory_Limit_Error;
      end if;
      for Index in 1 .. Doc.Length (Artifacts) loop
         declare
            Node : constant Jsonlib.Documents.Node := Doc.Element (Artifacts, Index);
            Entry_Item : constant Artifact :=
              (Artifact_Kind'Value (Doc.As_String (Doc.Member (Node, "kind"))), Path_Field (Doc, Node, "path"));
         begin
            if Doc.Length (Node) /= 2 then raise Ada.IO_Exceptions.Data_Error; end if;
            if Artifact_Paths.Contains (To_String (Entry_Item.Path)) then raise Ada.IO_Exceptions.Data_Error; end if;
            Artifact_Paths.Insert (To_String (Entry_Item.Path));
            Item.Artifacts.Append (Entry_Item);
            if Entry_Item.Kind /= Intermediate then Required := Required + 1; end if;
         end;
      end loop;
      if Required = 0 then raise Ada.IO_Exceptions.Data_Error; end if;
      for Index in 1 .. Doc.Length (Units) loop
         declare
            Node : constant Jsonlib.Documents.Node := Doc.Element (Units, Index);
            Unit : constant Proof_Unit := (Path_Field (Doc, Node, "source"), Path_Field (Doc, Node, "report"));
         begin
            if Doc.Length (Node) /= 2
              or else not Ada.Directories.Exists (Root & "/" & To_String (Unit.Source))
              or else Ada.Directories.Extension (To_String (Unit.Source)) not in "adb" | "ads"
              or else Ada.Directories.Simple_Name (To_String (Unit.Report)) /=
                Ada.Directories.Base_Name (To_String (Unit.Source)) & ".spark"
            then
               raise Ada.IO_Exceptions.Data_Error;
            end if;
            if Unit_Sources.Contains (Ada.Directories.Simple_Name (To_String (Unit.Source)))
              or else Unit_Reports.Contains (To_String (Unit.Report))
            then raise Ada.IO_Exceptions.Data_Error; end if;
            Unit_Sources.Insert (Ada.Directories.Simple_Name (To_String (Unit.Source)));
            Unit_Reports.Insert (To_String (Unit.Report));
            Item.Units.Append (Unit);
         end;
      end loop;
      Item.Digest := To_Unbounded_String (Identities.Canonical_Digest ([Identities.Text_Value (To_String (Text))]));
      Result := Make_Result (Success);
   exception
      when Inventory_Limit_Error =>
         Item := (others => <>);
         Result := Make_Result
           (Resource_Limit, "release inventory resource limit exceeded", "qm.release.inventory-limit");
      when others =>
         Item := (others => <>);
         Result := Make_Result
           (Incompatible_Contract, "missing or invalid release inventory", "qm.release.inventory");
   end Load;

   function Valid_Proof (Root : String; Item : Inventory) return Boolean is
      Obligations : Natural := 0;
      function Validate_Unit (Unit : Proof_Unit) return Boolean is
         Doc : Jsonlib.Documents.Document;
         Spark, Checks : Jsonlib.Documents.Node;
         procedure Require_Empty (Name : String) is
            Node : constant Jsonlib.Documents.Node := Doc.Member (Doc.Root, Name);
         begin
            if Doc.Kind (Node) /= Jsonlib.Documents.Array_Value or else Doc.Length (Node) /= 0 then
               raise Ada.IO_Exceptions.Data_Error;
            end if;
         end Require_Empty;
      begin
         if Hostkit.FS.Is_Link (Root & "/" & To_String (Unit.Report))
           or else not Hostkit.FS.Is_Same_Or_Inside
             (Hostkit.FS.Real_Path (Root & "/" & To_String (Unit.Report)), Hostkit.FS.Real_Path (Root))
         then return False; end if;
         Parse (Read_Regular_File (Root & "/" & To_String (Unit.Report)), Doc);
         if Doc.As_String (Doc.Member (Doc.Root, "progress")) /= "PROGRESS_PROOF"
           or else Doc.As_String (Doc.Member (Doc.Root, "stop_reason")) /= "STOP_REASON_NONE"
         then return False; end if;
         Require_Empty ("pragma_assume");
         Require_Empty ("skip_flow_proof");
         Require_Empty ("skip_proof");
         Spark := Doc.Member (Doc.Root, "spark");
         if Doc.Kind (Spark) /= Jsonlib.Documents.Object_Value or else Doc.Length (Spark) = 0 then
            return False;
         end if;
         for Index in 1 .. Doc.Length (Spark) loop
            if Doc.As_String (Doc.Element (Spark, Index)) /= "all" then return False; end if;
            declare
               Entity : constant Jsonlib.Documents.Node :=
                 Doc.Member (Doc.Member (Doc.Root, "entities"), Doc.Name (Spark, Index));
               Locations : constant Jsonlib.Documents.Node := Doc.Member (Entity, "sloc");
               Base : constant String := Ada.Directories.Base_Name (To_String (Unit.Source));
            begin
               if Doc.As_String (Doc.Member (Entity, "name")) = ""
                 or else Doc.Kind (Locations) /= Jsonlib.Documents.Array_Value
                 or else Doc.Length (Locations) = 0
               then return False; end if;
               for Position in 1 .. Doc.Length (Locations) loop
                  declare
                     File : constant String := Doc.As_String
                       (Doc.Member (Doc.Element (Locations, Position), "file"));
                  begin
                     if File /= Base & ".ads" and then File /= Base & ".adb" then return False; end if;
                  end;
               end loop;
            end;
         end loop;
         for Name of Text_Array'(To_Unbounded_String ("flow"), To_Unbounded_String ("proof")) loop
            Checks := Doc.Member (Doc.Root, To_String (Name));
            if Doc.Kind (Checks) /= Jsonlib.Documents.Array_Value then return False; end if;
            for Index in 1 .. Doc.Length (Checks) loop
               declare
                  Check : constant Jsonlib.Documents.Node := Doc.Element (Checks, Index);
                  How : constant String := Doc.As_String (Doc.Member (Check, "how_proved"));
                  File : constant String := Doc.As_String (Doc.Member (Check, "file"));
                  Base : constant String := Ada.Directories.Base_Name (To_String (Unit.Source));
               begin
                  if Doc.As_String (Doc.Member (Check, "severity")) /= "info"
                    or else How not in "flow" | "prover" | "interval"
                    or else Doc.As_String (Doc.Member (Check, "rule")) = ""
                    or else (File /= Base & ".ads" and then File /= Base & ".adb")
                  then return False; end if;
                  Obligations := Obligations + 1;
               end;
            end loop;
         end loop;
         return True;
      end Validate_Unit;
   begin
      if Item.Units.Is_Empty then return False; end if;
      for Unit of Item.Units loop
         if not Validate_Unit (Unit) then return False; end if;
      end loop;
      return Obligations > 0;
   exception
      when others => return False;
   end Valid_Proof;
end Quality_Manager.Release_Policy;
