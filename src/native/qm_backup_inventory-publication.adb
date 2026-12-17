with Hostkit.Durability;
with Interfaces.C;
with Quality_Manager.Frames;

separate (QM_Backup_Inventory)
package body Publication is
   package H renames Hostkit.Durability;
   package L renames Hostkit.Directory_Listing;
   package Frames renames Quality_Manager.Frames;
   use type H.Outcome;
   use type IO.Count;
   use type L.Entry_Kind;
   use type M.Entry_Identity;
   use type Interfaces.C.int;
   Limit : constant := 32 * 1_024 ** 2;
   Magic : constant String := "qm-backup-v1";
   File_Name : constant String := "manifest.v1";

   procedure Check_Leaf (Leaf : String) is
   begin
      Require (Leaf'Length in 1 .. 110 and then
               (for all Ch of Leaf => Ch in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '_')
               and then Ada.Strings.Fixed.Index (Leaf, "pending-") /= Leaf'First, "invalid publication name");
   end Check_Leaf;

   function Encode (Leaf : String; Data : Inventory) return String is
      Buffer : Text;
      procedure Put (Value : String) is
      begin
         Frames.Put (Buffer, Value);
         Require (Length (Buffer) <= Limit, "manifest exceeds bound");
      end Put;
      procedure Describe (Value : Descriptor) is
      begin
         Put (To_String (Value.Identity));
         Put (To_String (Value.Snapshot));
         Put (Value.Schema'Image);
         Put (Value.Generation'Image);
      end Describe;
   begin
      Require (Data.Evidence_Checked, "unchecked candidate history");
      Put (Magic);
      Put (Leaf);
      for Value of Data.Sources loop Describe (Value); end loop;
      Put (Data.Native.Last_Index'Image);
      for Value of Data.Native loop Describe (Value); end loop;
      Put (Data.Verified_Exports'Image);
      Put (Data.Bytes'Image);
      Put (Natural'Image (Natural (Data.Items.Length)));
      for Cursor in Data.Items.Iterate loop
         declare
            Value : constant Member := Members.Element (Cursor);
         begin
            Put (Members.Key (Cursor));
            Put (Value.Kind'Image);
            Put (Value.Directory'Image);
            Put (Value.Mode'Image);
            Put (Value.Bytes'Image);
            Put (To_String (Value.SHA256));
         end;
      end loop;
      return To_String (Buffer);
   end Encode;

   function Decode (Leaf, Bytes : String) return Inventory is
      Cursor : Positive := Bytes'First;
      function Take return String is (Frames.Take (Bytes, Cursor));
      function Read_Descriptor return Descriptor is
         Value : Descriptor;
      begin
         Value.Identity := U (Take);
         Value.Snapshot := U (Take);
         Value.Schema := Positive'Value (Take);
         Value.Generation := Natural'Value (Take);
         Require (Length (Value.Identity) > 0 and then Length (Value.Snapshot) > 0, "missing owner");
         return Value;
      end Read_Descriptor;
      Data : Inventory;
      Count : Natural;
      Configured, Has_Policy : Boolean := False;
      procedure Mandatory (Key : String; Kind : Role; Directory : Boolean := False) is
      begin
         Require (Data.Items.Contains (Key) and then Data.Items (Key).Kind = Kind
                  and then Data.Items (Key).Directory = Directory, "missing mandatory member " & Key);
      end Mandatory;
   begin
      Require (Take = Magic and then Take = Leaf, "manifest version or destination mismatch");
      for Value of Data.Sources loop Value := Read_Descriptor; end loop;
      Require (Data.Sources (Coordinator).Schema = 3 and then Data.Sources (Assessment).Schema = 8
               and then Data.Sources (Improvement).Schema = 8, "unsupported database schema");
      Count := Positive'Value (Take);
      Require (Count <= 64, "invalid workflow count");
      for J in 1 .. Count loop Data.Native.Append (Read_Descriptor); end loop;
      Require ((for all Value of Data.Native => Value.Schema = 1), "unsupported workflow schema");
      Data.Evidence_Checked := True;
      Data.Verified_Exports := Natural'Value (Take);
      Data.Bytes := Byte_Count'Value (Take);
      Count := Positive'Value (Take);
      Require (Count <= 100_000, "invalid member count");
      for J in 1 .. Count loop
         declare
            Name : constant String := Take;
            Value : Member;
         begin
            Value.Kind := Role'Value (Take);
            Value.Directory := Boolean'Value (Take);
            Value.Mode := Natural'Value (Take);
            Value.Bytes := Byte_Count'Value (Take);
            Value.SHA256 := U (Take);
            Require (Value.Mode <= 8#777# and then
                     (if Value.Directory then Value.Bytes = 0 and then Length (Value.SHA256) = 0
                      else Length (Value.SHA256) = 64), "invalid member attributes");
            if Value.Kind in Configuration | Policy then
               Require (not Value.Directory and then
                        Ada.Strings.Fixed.Index (Name, Value.Kind'Image & "/") = Name'First,
                        "invalid configuration role");
               Configured := Configured or Value.Kind = Configuration;
               Has_Policy := Has_Policy or Value.Kind = Policy;
            end if;
            Data.Items.Insert (Name, Value);
         end;
      end loop;
      Require (Configured and then Has_Policy and then Data.Bytes <= 64 * 1_024 ** 3, "missing policy or bad size");
      Mandatory ("databases/coordinator", Coordinator_DB);
      Mandatory ("databases/assessment", Assessment_DB);
      Mandatory ("databases/improvement", Improvement_DB);
      for J in 1 .. Data.Native.Last_Index loop
         Mandatory ("git/" & Number (J) & "/HEAD", Git_Objects);
         Mandatory ("git/" & Number (J) & "/objects", Git_Objects, True);
         Mandatory ("git/" & Number (J) & "/refs", Git_Objects, True);
         Mandatory ("workflows/" & Number (J), Native_State, True);
         Mandatory ("workflows/" & Number (J) & "/format.rec", Native_State);
      end loop;
      Require (Cursor > Bytes'Last and then Encode (Leaf, Data) = Bytes, "noncanonical manifest");
      return Data;
   end Decode;

   procedure Write (Path, Bytes : String) is
      File : IO.File_Type;
   begin
      Require (not D.Exists (Path) and then not Hostkit.Fs.Is_Link (Path), "manifest collision");
      IO.Create (File, IO.Out_File, Path);
      String'Write (IO.Stream (File), Bytes);
      IO.Close (File);
      Require (M.Set_Exact_Permissions (Path, 8#600#), "cannot protect manifest");
   end Write;

   function Restored_Name (Name : String; Value : Member; Count : Positive) return String is
      function Starts (Prefix : String) return Boolean is
        (Ada.Strings.Fixed.Index (Name, Prefix & "/") = Name'First);
      function Tree (Prefix : String) return Boolean is (Name = Prefix or else Starts (Prefix));
   begin
      case Value.Kind is
         when Configuration | Policy =>
            declare
               Prefix : constant String := Value.Kind'Image & "/";
               Index : constant Positive := Positive'Value (Name (Name'First + Prefix'Length .. Name'Last));
            begin
               Require (Name = Prefix & Number (Index), "invalid configuration member");
            end;
         when Coordinator_DB => Require (Name = "databases/coordinator", "wrong coordinator role");
         when Assessment_DB => Require (Name = "databases/assessment", "wrong assessment role");
         when Improvement_DB => Require (Name = "databases/improvement", "wrong improvement role");
         when Native_State | Git_Objects =>
            for J in 1 .. Count loop
               declare
                  Prefix : constant String := (if Value.Kind = Native_State then "workflows/" else "git/") & Number (J);
                  Root : constant String := "projects/" & Number (J) & "/";
               begin
                  if Tree (Prefix) then
                     if Value.Kind = Native_State then
                        return Root & F.State_Directory & Name (Name'First + Prefix'Length .. Name'Last);
                     end if;
                     Require ((Name = Prefix & "/HEAD" or else Name = Prefix & "/index"
                               or else Name = Prefix & "/packed-refs" or else Tree (Prefix & "/objects")
                               or else Tree (Prefix & "/refs") or else Tree (Prefix & "/logs")
                               or else Tree (Prefix & "/worktrees"))
                              and then not Tree (Prefix & "/objects/info/alternates")
                              and then not Tree (Prefix & "/objects/info/http-alternates"), "unsafe Git member");
                     return Root & ".git" & Name (Name'First + Prefix'Length .. Name'Last);
                  end if;
               end;
            end loop;
            raise Refused with "foreign project member";
         when Candidate_Evidence => raise Refused with "unbound candidate data";
      end case;
      return Name;
   end Restored_Name;

   function Load (Root, Leaf, Expected : String; Sync : Boolean; Staged : Boolean := False) return Inventory is
      Path : constant String := Root & "/" & File_Name;
      Data : Inventory;
      Seen, Parents : Paths.Set;
      Device : constant M.Entry_Identity := M.Entry_Identity_Of (Root);
      Total : Byte_Count := 0;
      procedure Visit (Name : String; Depth : Natural) is
         Dir : constant String := (if Name = "" then Root else Root & "/" & Name);
         Children : L.Entry_Vectors.Vector;
      begin
         Require (Depth <= 68 and then L.List (Dir, Children), "unreadable backup directory");
         for Child of Children loop
            declare
               Key : constant String := (if Name = "" then Child.Name else Name & "/" & Child.Name);
               Target : constant String := Root & "/" & Key;
            begin
               Check_Path (Target);
               declare
                  Actual : constant M.Entry_Identity := M.Entry_Identity_Of (Target);
               begin
                  Require (Device.Available and then Actual.Available and then Actual.Volume = Device.Volume,
                           "unexpected mounted backup member");
               end;
               if Key = File_Name then
                  Require (Child.Kind = L.Regular_File, "invalid manifest carrier");
               elsif Data.Items.Contains (Key) then
                  declare
                     Value : constant Member := Data.Items (Key);
                  begin
                     Seen.Insert (Key);
                     if Value.Directory then
                        Require (Child.Kind = L.Directory
                                 and then (not Staged or else Permissions (Target) = Value.Mode),
                                 "expected directory");
                     else
                        Require (Child.Kind = L.Regular_File and then Inspect (Target, Value.Kind, Value.Bytes) = Value,
                                 "changed backup member: " & Key);
                        Total := Total + Value.Bytes;
                     end if;
                  end;
               else
                  Require (Child.Kind = L.Directory and then Parents.Contains (Key), "unexpected backup member");
               end if;
               if Child.Kind = L.Directory then
                  Visit (Key, Depth + 1);
               elsif Sync then
                  Require (H.Sync_File (Target) = H.Synced, "cannot sync backup file");
               end if;
            end;
         end loop;
         if Sync then Require (H.Sync_Directory (Dir) = H.Synced, "cannot sync backup directory"); end if;
      end Visit;
   begin
      Check_Path (Root);
      Check_Path (Path);
      Require (M.Private_To_Current_User (Root) and then D.Kind (Path) = D.Ordinary_File
               and then Permissions (Path) = 8#600# and then Byte_Count (D.Size (Path)) in 1 .. Limit,
               "unsafe backup or manifest");
      declare
         File : IO.File_Type;
         Buffer : Text;
      begin
         IO.Open (File, IO.In_File, Path);
         while not IO.End_Of_File (File) loop
            declare
               Block : String (1 .. Natural (IO.Count'Min (8192, IO.Size (File) - IO.Index (File) + 1)));
            begin
               Require (Block'Length > 0 and then Length (Buffer) + Block'Length <= Limit, "manifest grew");
               String'Read (IO.Stream (File), Block);
               Append (Buffer, Block);
            end;
         end loop;
         IO.Close (File);
         Require (GNAT.SHA256.Digest (To_String (Buffer)) = Expected, "manifest checksum mismatch");
         Data := Decode (Leaf, To_String (Buffer));
         if Staged then
            declare
               Layout : Members.Map;
            begin
               for Cursor in Data.Items.Iterate loop
                  Layout.Insert (Restored_Name (Members.Key (Cursor), Members.Element (Cursor), Data.Native.Last_Index),
                                 Members.Element (Cursor));
               end loop;
               Data.Items.Move (Layout);
            end;
         end if;
      end;
      for Cursor in Data.Items.Iterate loop
         declare
            Key : constant String := Members.Key (Cursor);
         begin
            for J in Key'Range loop
               if Key (J) = '/' then Parents.Include (Key (Key'First .. J - 1)); end if;
            end loop;
         end;
      end loop;
      Visit ("", 0);
      Require (Natural (Seen.Length) = Natural (Data.Items.Length) and then Total = Data.Bytes,
               "incomplete backup");
      return Data;
   exception
      when Refused => raise;
      when others => raise Refused with "invalid or unreadable backup";
   end Load;

   function Verify (Path, Expected_SHA256 : String) return Inventory is
      Leaf : constant String := D.Simple_Name (Path);
   begin
      Check_Leaf (Leaf);
      return Load (Path, Leaf, Expected_SHA256, False);
   end Verify;

   procedure Move (Source, Target : String) is
      function Rename_Exclusive
        (Old_Dir : Interfaces.C.int; Old_Path : Interfaces.C.char_array;
         New_Dir : Interfaces.C.int; New_Path : Interfaces.C.char_array; Flags : Interfaces.C.unsigned)
         return Interfaces.C.int with Import, Convention => C, External_Name => "renameat2";
   begin
      Require (Rename_Exclusive (-100, Interfaces.C.To_C (Source), -100, Interfaces.C.To_C (Target), 1) = 0,
               "atomic no-replace rename failed");
   end Move;

   function Publish
     (Parent, Leaf : String; Stage : not null access function (Pending : String) return Inventory;
      Seal : access procedure (Digest : String) := null) return String is
      Pending : constant String := "pending-" & Leaf;
      Root : constant String := Parent & "/" & Pending;
      Final : constant String := Parent & "/" & Leaf;
      Base : constant M.Entry_Identity := M.Entry_Identity_Of (Parent);
   begin
      Check_Leaf (Leaf);
      Check_Path (Parent);
      Require (Base.Available and then not D.Exists (Final) and then not Hostkit.Fs.Is_Link (Final),
               "publication collision");
      declare
         Data : constant Inventory := Stage (Pending);
         Created : constant M.Entry_Identity := M.Entry_Identity_Of (Root);
         Bytes : constant String := Encode (Leaf, Data);
         Hash : constant String := GNAT.SHA256.Digest (Bytes);
      begin
         Require (Created.Available and then Created.Volume = Base.Volume, "staging volume changed");
         Write (Root & "/" & File_Name, Bytes);
         Require (Load (Root, Leaf, Hash, True) = Data and then Base = M.Entry_Identity_Of (Parent)
                  and then Created = M.Entry_Identity_Of (Root), "backup changed during publication");
         if Seal /= null then Seal (Hash); end if;
         Move (Root, Final);
         if H.Sync_Directory (Parent) /= H.Synced then raise Durability_Unknown with Hash; end if;
         return Hash;
      end;
   end Publish;

   function Publish_Portfolio
     (Sources : Bindings; Inputs : Requirements; Runner, Parent, Leaf : String) return String is
      function Stage (Pending : String) return Inventory is
        (Stage_Portfolio (Sources, Inputs, Runner, Parent & "/" & Pending));
   begin
      return Publish (Parent, Leaf, Stage'Access);
   end Publish_Portfolio;

   function Publish_Configured
     (Config_Path, Deployment, UUID_Path, Leaf : String; Sources : Bindings) return String is
      Settings : Quality_Manager.Config.Settings;
      Status : R.Operation_Result;
      function Stage (Pending : String) return Inventory is
        (Stage_Configured (Config_Path, Deployment, UUID_Path, Pending, Sources));
   begin
      Quality_Manager.Config.Load_Production (Config_Path, Deployment, Settings, Status);
      Require (Status.Kind = R.Success, "invalid publication configuration");
      return Publish (To_String (Settings.Production.Backup_Directory), Leaf, Stage'Access);
   end Publish_Configured;
   package body Restoration is separate;
   package body Schedule is separate;
end Publication;
