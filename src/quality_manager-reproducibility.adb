with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Directories;
with Ada.Streams;
with Ada.Strings.Fixed;
with Ada.Characters.Handling;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with CryptoLib.Hashes;
with CryptoLib.Random;
with CryptoLib.Errors;
with GNAT.OS_Lib;
with Hostkit.FS;
with Hostkit.Regular_Files;
with Hostkit.Private_Paths;
with Hostkit.Metadata;
with Hostkit.Durability;

package body Quality_Manager.Reproducibility is
   use Quality_Manager.Results;
   use type Ada.Directories.File_Kind;
   use type Ada.Directories.File_Size;
   use type Ada.Streams.Stream_Element_Offset;
   use type GNAT.OS_Lib.File_Descriptor;
   use type CryptoLib.Errors.Status;
   use type Hostkit.Private_Paths.Create_Outcome;
   use type Hostkit.FS.Delete_Tree_Outcome;
   use type Hostkit.Durability.Outcome;
   use type Quality_Manager.Identities.Operation_Id;

   package Manifests is new Ada.Containers.Indefinite_Ordered_Maps
     (Key_Type => String, Element_Type => String);

   type Inventory_Budget is record
      Limits : Quality_Manager.Release_Policy.Inventory_Limits;
      Files, Paths, Manifest, Bytes : Natural := 0;
   end record;

   procedure Consume (Used : in out Natural; Amount : Natural; Maximum : Positive) is
   begin
      if Amount > Maximum - Used then raise Quality_Manager.Release_Policy.Inventory_Limit_Error; end if;
      Used := Used + Amount;
   end Consume;

   procedure Admit (Budget : in out Inventory_Budget; Path : String; Depth : Positive) is
   begin
      if Depth > Budget.Limits.Maximum_Depth then raise Quality_Manager.Release_Policy.Inventory_Limit_Error; end if;
      Consume (Budget.Files, 1, Budget.Limits.Maximum_Files);
      Consume (Budget.Paths, Path'Length, Budget.Limits.Maximum_Path_Bytes);
      Consume (Budget.Manifest, Path'Length, Budget.Limits.Maximum_Manifest_Bytes);
      Consume (Budget.Manifest, 96, Budget.Limits.Maximum_Manifest_Bytes);
   end Admit;

   function Ownership_Text (Path : String; Operation : Quality_Manager.Identities.Operation_Id) return String is
      Id : constant Hostkit.Metadata.Entry_Identity := Hostkit.Metadata.Entry_Identity_Of (Path);
   begin
      if not Id.Available then raise Program_Error; end if;
      return Quality_Manager.Identities.Operation_Id'Image (Operation) & ASCII.LF & Path & ASCII.LF
        & Id.Volume'Image & Id.File_Number'Image & Id.Generation_High'Image & Id.Generation_Low'Image & ASCII.LF;
   end Ownership_Text;

   function Hex (Value : CryptoLib.Hashes.SHA256_Digest) return String is
      Alphabet : constant String := "0123456789abcdef";
      Answer   : String (1 .. Value'Length * 2);
      Position : Positive := Answer'First;
   begin
      for Byte of Value loop
         Answer (Position) := Alphabet (Natural (Byte) / 16 + 1);
         Answer (Position + 1) := Alphabet (Natural (Byte) mod 16 + 1);
         Position := Position + 2;
      end loop;
      return Answer;
   end Hex;

   function File_Digest (Path : String; Budget : in out Inventory_Budget; Valid : out Boolean) return String is
      File      : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Supported : Boolean;
      Buffer    : Ada.Streams.Stream_Element_Array (1 .. 64 * 1_024);
      Count     : Integer;
      Context   : CryptoLib.Hashes.SHA256_Context;
   begin
      File := Hostkit.Regular_Files.Open_Read (Path, False, Supported);
      Valid := Supported and then File /= GNAT.OS_Lib.Invalid_FD;
      if not Valid then
         return "";
      end if;
      CryptoLib.Hashes.Initialize_SHA256 (Context);
      loop
         Count := GNAT.OS_Lib.Read (File, Buffer'Address, Buffer'Length);
         if Count < 0 then
            GNAT.OS_Lib.Close (File);
            Valid := False;
            return "";
         end if;
         exit when Count = 0;
         Consume (Budget.Bytes, Natural (Count), Budget.Limits.Maximum_Hash_Bytes);
         CryptoLib.Hashes.Update
           (Context, Buffer (Buffer'First .. Buffer'First
            + Ada.Streams.Stream_Element_Offset (Count) - 1));
      end loop;
      GNAT.OS_Lib.Close (File);
      File := GNAT.OS_Lib.Invalid_FD;
      return Hex (CryptoLib.Hashes.Finalize (Context));
   exception
      when Quality_Manager.Release_Policy.Inventory_Limit_Error =>
         if File /= GNAT.OS_Lib.Invalid_FD then GNAT.OS_Lib.Close (File); end if;
         raise;
      when others =>
         if File /= GNAT.OS_Lib.Invalid_FD then
            GNAT.OS_Lib.Close (File);
         end if;
         Valid := False;
         return "";
   end File_Digest;

   procedure Copy_Tree
     (Source    : String;
      Target    : String;
      Result    : out Operation_Result;
      Budget    : in out Inventory_Budget;
      Relative  : String := "";
      Depth     : Positive := 1) is
      Search : Ada.Directories.Search_Type;
      Item_Entry : Ada.Directories.Directory_Entry_Type;
   begin
      Ada.Directories.Create_Path (Target);
      Ada.Directories.Start_Search
        (Search, Source, "*", [others => True]);
      while Ada.Directories.More_Entries (Search) loop
         Ada.Directories.Get_Next_Entry (Search, Item_Entry);
         declare
            Name : constant String := Ada.Directories.Simple_Name (Item_Entry);
            From : constant String := Ada.Directories.Full_Name (Item_Entry);
            To   : constant String := Ada.Directories.Compose (Target, Name);
            Kind : constant Ada.Directories.File_Kind := Ada.Directories.Kind (Item_Entry);
         begin
            if Name in "." | ".." | ".git" then
               null;
            else
               Admit (Budget, Relative & "/" & Name, Depth);
               if Hostkit.FS.Is_Link (From) then
                  Result := Make_Result
                    (Invalid_Request, "source tree contains an unsupported symbolic link",
                     "qm.release.workspace-link");
                  Ada.Directories.End_Search (Search);
                  return;
               elsif Kind = Ada.Directories.Directory then
                  Copy_Tree (From, To, Result, Budget, Relative & "/" & Name, Depth + 1);
                  if Result.Kind /= Success then
                     Ada.Directories.End_Search (Search);
                     return;
                  end if;
               elsif Kind = Ada.Directories.Ordinary_File then
                  if Ada.Directories.Size (From) > Ada.Directories.File_Size
                    (Budget.Limits.Maximum_Hash_Bytes - Budget.Bytes)
                  then raise Quality_Manager.Release_Policy.Inventory_Limit_Error; end if;
                  Consume (Budget.Bytes, Natural (Ada.Directories.Size (From)), Budget.Limits.Maximum_Hash_Bytes);
                  Ada.Directories.Copy_File (From, To);
               else
                  Result := Make_Result
                    (Invalid_Request, "source tree contains an unsupported special file",
                     "qm.release.workspace-special");
                  Ada.Directories.End_Search (Search);
                  return;
               end if;
            end if;
         end;
      end loop;
      Ada.Directories.End_Search (Search);
      Result := Make_Result (Success);
   exception
      when others =>
         Ada.Directories.End_Search (Search);
         raise;
   end Copy_Tree;

   procedure Prepare_Clean_Workspace
     (Source    : String;
      Operation : Quality_Manager.Identities.Operation_Id;
      Workspace : out Unbounded_String;
      Result    : out Operation_Result;
      Copy_Source : Boolean := True;
      Limits : Quality_Manager.Release_Policy.Inventory_Limits := (others => <>)) is
      Random : CryptoLib.Random.Random_Source;
      Bytes : Ada.Streams.Stream_Element_Array (1 .. 32);
      File : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Budget : Inventory_Budget := (Limits => Limits, others => <>);
   begin
      Workspace := Null_Unbounded_String;
      if not Ada.Directories.Exists (Source)
        or else Ada.Directories.Kind (Source) /= Ada.Directories.Directory
      then
         Result := Make_Result (Not_Found, "release source directory is unavailable", "qm.release.source");
      else
         if Operation = 0 then raise Program_Error; end if;
         CryptoLib.Random.Initialize_Production (Random);
         if CryptoLib.Random.Fill (Random, Bytes) /= CryptoLib.Errors.Ok then raise Program_Error; end if;
         declare
            Path : constant String := "/tmp/quality-manager-release-" & Hex (CryptoLib.Hashes.SHA256_Digest (Bytes));
         begin
            if Hostkit.Private_Paths.Create_Directory (Path) /= Hostkit.Private_Paths.Created then
               raise Program_Error;
            end if;
            Workspace := To_Unbounded_String (Path);
            File := Hostkit.Regular_Files.Create_New (Path & "/owner", Mode => 8#600#);
            if File = GNAT.OS_Lib.Invalid_FD then raise Program_Error; end if;
            declare
               Marker : constant String := Ownership_Text (Path, Operation);
            begin
               if GNAT.OS_Lib.Write (File, Marker'Address, Marker'Length) /= Marker'Length
                 or else Hostkit.Durability.Sync_Descriptor (Integer (File)) /= Hostkit.Durability.Synced
               then raise Program_Error; end if;
            end;
            GNAT.OS_Lib.Close (File);
            File := GNAT.OS_Lib.Invalid_FD;
            if Hostkit.Durability.Sync_Directory (Path) /= Hostkit.Durability.Synced then
               raise Program_Error;
            end if;
            if Copy_Source then
               Copy_Tree (Source, Path & "/tree", Result, Budget);
            else
               Result := Make_Result (Success);
            end if;
         end;
      end if;
   exception
      when Quality_Manager.Release_Policy.Inventory_Limit_Error =>
         Result := Make_Result (Resource_Limit, "workspace inventory limit exceeded", "qm.release.inventory-limit");
      when others =>
         if File /= GNAT.OS_Lib.Invalid_FD then GNAT.OS_Lib.Close (File); end if;
         Result := Make_Result
           (Execution_Error, "cannot prepare clean release workspace", "qm.release.workspace-copy");
   end Prepare_Clean_Workspace;

   procedure Artifact_Manifest
     (Root : String;
      Inventory : Quality_Manager.Release_Policy.Inventory;
      Digest : out Unbounded_String;
      Result : out Operation_Result) is
      Items : Manifests.Map;
      Text : Unbounded_String;
      Valid : Boolean;
      Budget : Inventory_Budget := (Limits => Inventory.Limits, others => <>);
      use type Quality_Manager.Release_Policy.Artifact_Kind;
   begin
      Digest := Null_Unbounded_String;
      if Hostkit.FS.Is_Link (Root) then raise Program_Error; end if;
      for Item of Inventory.Artifacts loop
         if Item.Kind /= Quality_Manager.Release_Policy.Intermediate then
            declare
               Key : constant String := To_String (Item.Path);
               Path : constant String := Root & "/" & Key;
               Depth : Positive := 1;
            begin
               for Char of Key loop
                  if Char = '/' then Depth := Depth + 1; end if;
               end loop;
               Admit (Budget, Key, Depth);
               if not Hostkit.FS.Is_Same_Or_Inside (Hostkit.FS.Real_Path (Path), Hostkit.FS.Real_Path (Root))
               then raise Program_Error; end if;
               Items.Insert (Key, File_Digest (Path, Budget, Valid));
               if not Valid then raise Program_Error; end if;
            end;
         end if;
      end loop;
      if Items.Is_Empty then raise Program_Error; end if;
      for Position in Items.Iterate loop
         Append (Text, Quality_Manager.Identities.Canonical_Digest
           ([Quality_Manager.Identities.Text_Value (Manifests.Key (Position)),
             Quality_Manager.Identities.Text_Value (Manifests.Element (Position))]));
      end loop;
      Digest := To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Text))]));
      Result := Make_Result (Success);
   exception
      when Quality_Manager.Release_Policy.Inventory_Limit_Error =>
         Digest := Null_Unbounded_String;
         Result := Make_Result (Resource_Limit, "artifact inventory limit exceeded", "qm.release.inventory-limit");
      when others =>
         Digest := Null_Unbounded_String;
         Result := Make_Result (Integrity_Error, "release artifact missing or unsafe", "qm.release.artifact");
   end Artifact_Manifest;

   procedure Source_Manifest
     (Source, Root : String;
      Digest : out Unbounded_String;
      Result : out Operation_Result;
      Limits : Quality_Manager.Release_Policy.Inventory_Limits := (others => <>);
      Inventory : Quality_Manager.Release_Policy.Inventory := (others => <>)) is
      Items : Manifests.Map;
      Text : Unbounded_String;
      Budget : Inventory_Budget := (Limits => Limits, others => <>);

      function Generated_Addition (Key : String) return Boolean is
         use type Quality_Manager.Release_Policy.Artifact_Kind;
         Extension : constant String := Ada.Characters.Handling.To_Lower (Ada.Directories.Extension (Key));
         Source_Input : constant Boolean := Extension in "adb" | "ads" | "gpr" | "cgpr" | "c" | "h" | "cpp" | "hpp";
      begin
         if Ada.Directories.Exists (Source & "/" & Key) then return False; end if;
         for Artifact of Inventory.Artifacts loop
            if To_String (Artifact.Path) = Key then
               return not Source_Input or else Artifact.Kind = Quality_Manager.Release_Policy.Generated_Source;
            end if;
         end loop;
         if Source_Input then return False; end if;
         for Unit of Inventory.Units loop
            if To_String (Unit.Report) = Key then return True; end if;
         end loop;
         --  Only known compiler/binder/diagnostic intermediates may be added implicitly. An unknown suffix
         --  remains part of source integrity, including scripts or configuration in generated directories.
         return (Ada.Strings.Fixed.Index (Key, "obj/") = 1 or else Ada.Strings.Fixed.Index (Key, "alire/") = 1)
           and then Extension in "o" | "ali" | "bexch" | "stdout" | "stderr" | "log";
      end Generated_Addition;

      procedure Scan (Relative : String; Depth : Positive := 1) is
         Search : Ada.Directories.Search_Type;
         Entry_Item : Ada.Directories.Directory_Entry_Type;
      begin
         Ada.Directories.Start_Search (Search, Root & "/" & Relative, "*", [others => True]);
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Entry_Item);
            declare
               Name : constant String := Ada.Directories.Simple_Name (Entry_Item);
               Key : constant String := (if Relative = "" then Name else Relative & "/" & Name);
               Valid : Boolean;
            begin
               if Name in "." | ".." | ".git" then
                  null;
               else
                  Admit (Budget, Key, Depth);
                  if Hostkit.FS.Is_Link (Ada.Directories.Full_Name (Entry_Item)) then
                     raise Program_Error;
                  elsif Ada.Directories.Kind (Entry_Item) = Ada.Directories.Directory then
                     Scan (Key, Depth + 1);
                  elsif not Generated_Addition (Key) then
                     Items.Insert (Key, File_Digest (Root & "/" & Key, Budget, Valid));
                     if not Valid then raise Program_Error; end if;
                  end if;
               end if;
            end;
         end loop;
         Ada.Directories.End_Search (Search);
      exception
         when others =>
            Ada.Directories.End_Search (Search);
            raise;
      end Scan;
   begin
      Digest := Null_Unbounded_String;
      if Hostkit.FS.Is_Link (Source) or else Hostkit.FS.Is_Link (Root) then raise Program_Error; end if;
      Scan ("");
      for Position in Items.Iterate loop
         Append (Text, Quality_Manager.Identities.Canonical_Digest
           ([Quality_Manager.Identities.Text_Value (Manifests.Key (Position)),
             Quality_Manager.Identities.Text_Value (Manifests.Element (Position))]));
      end loop;
      Digest := To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Text))]));
      Result := Make_Result (Success);
   exception
      when Quality_Manager.Release_Policy.Inventory_Limit_Error =>
         Digest := Null_Unbounded_String;
         Result := Make_Result (Resource_Limit, "source inventory limit exceeded", "qm.release.inventory-limit");
      when others =>
         Digest := Null_Unbounded_String;
         Result := Make_Result
           (Integrity_Error, "source inventory changed or unavailable", "qm.release.source-manifest");
   end Source_Manifest;

   procedure Remove_Workspace
     (Workspace : String;
      Operation : Quality_Manager.Identities.Operation_Id;
      Result    : out Operation_Result) is
      Prefix : constant String := "/tmp/quality-manager-release-";
   begin
      if Workspace'Length <= Prefix'Length
        or else Workspace (Workspace'First .. Workspace'First + Prefix'Length - 1) /= Prefix
        or else Ada.Strings.Fixed.Index
          (Workspace (Workspace'First + Prefix'Length .. Workspace'Last), "/") > 0
      then
         Result := Make_Result
           (Invalid_Request, "release workspace path is unsafe", "qm.release.workspace-path");
      elsif not Hostkit.FS.Entry_Is_Absent (Workspace) then
         if Hostkit.FS.Is_Link (Workspace)
           or else not Hostkit.Metadata.Private_To_Current_User (Workspace)
           or else Operation = 0
           or else Quality_Manager.Release_Policy.Read_Regular_File (Workspace & "/owner") /=
             Ownership_Text (Workspace, Operation)
         then
            Result := Make_Result (Integrity_Error, "release workspace is unowned", "qm.release.workspace-owner");
         elsif Hostkit.FS.Delete_Tree_No_Follow (Workspace) /= Hostkit.FS.Tree_Deleted then
            Result := Make_Result (Execution_Error, "workspace cleanup refused", "qm.release.workspace-remove");
         else
            Result := Make_Result (Success);
         end if;
      else
         Result := Make_Result (Success);
      end if;
   exception
      when others =>
         Result := Make_Result
           (Execution_Error, "cannot remove release workspace", "qm.release.workspace-remove");
   end Remove_Workspace;
end Quality_Manager.Reproducibility;
