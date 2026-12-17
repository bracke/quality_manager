with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada_Quality.Reporting.Snapshots;
with Ada_Quality_Summary.Repository.Quiescence;
with GNAT.OS_Lib;
with GNAT.SHA256;
with Hostkit.Directory_Listing;
with Hostkit.Fs;
with Hostkit.Metadata;
with Model_Runner.Errors;
with Model_Runner.Framework.Stores;
with Quality_Manager.Config;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Results;
with Improve.Storage.Snapshots;
with Model_Runner.Framework.State_Snapshots;
with Quality_Manager.Storage.Snapshots;

package body QM_Backup_Inventory is
   package C renames Quality_Manager.Storage.Snapshots;
   package A renames Ada_Quality.Reporting.Snapshots;
   package I renames Improve.Storage.Snapshots;
   package N renames Model_Runner.Framework.State_Snapshots;
   package S renames Ada_Quality_Summary.Repository.Quiescence;
   package D renames Ada.Directories;
   package IO renames Ada.Streams.Stream_IO;
   package Paths is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use type Ada.Streams.Stream_Element_Offset;
   use type D.File_Kind;
   use type Members.Map;

   procedure Require (Condition : Boolean; Detail : String) is
   begin
      if not Condition then raise Refused with Detail; end if;
   end Require;

   procedure Check_Path (Path : String) is
   begin
      Require (Path'Length > 1 and then Path (Path'First) = '/'
               and then GNAT.OS_Lib.Normalize_Pathname (Path, Resolve_Links => True) = Path
               and then not Hostkit.Fs.Is_Link (Path) and then D.Exists (Path),
               "missing or noncanonical backup input: " & Path);
   end Check_Path;

   function Permissions (Path : String) return Natural is
      Available : Boolean;
      Mode : constant Natural := Hostkit.Metadata.File_Permission_Bits (Path, Available);
   begin
      Require (Available and then Mode <= 8#777#, "unsupported file permissions: " & Path);
      return Mode;
   end Permissions;

   function Inspect (Path : String; Kind : Role; Available : Byte_Count) return Member is
      File : IO.File_Type;
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. 65_536);
      Last : Ada.Streams.Stream_Element_Offset;
      Count : Byte_Count := 0;
   begin
      Require (D.Kind (Path) = D.Ordinary_File, "unsupported backup carrier");
      Require (Byte_Count (D.Size (Path)) <= Available, "backup byte limit exceeded");
      IO.Open (File, IO.In_File, Path, Form => "shared=no");
      while not IO.End_Of_File (File) loop
         IO.Read (File, Buffer, Last);
         Require (Last > 0 and then Byte_Count (Last) <= Available - Count, "backup input grew beyond limit");
         GNAT.SHA256.Update (Hash, Buffer (1 .. Last));
         Count := Count + Byte_Count (Last);
      end loop;
      IO.Close (File);
      Require (Count = Byte_Count (D.Size (Path)), "backup input size changed");
      return (Kind, False, Permissions (Path), Count, To_Unbounded_String (GNAT.SHA256.Digest (Hash)));
   exception
      when others =>
         if IO.Is_Open (File) then IO.Close (File); end if;
         raise;
   end Inspect;

   package P renames Quality_Manager.Integrations.Processes;
   package M renames Hostkit.Metadata;
   package DB renames Quality_Manager.Storage;
   package R renames Quality_Manager.Results;
   package F renames Model_Runner.Framework;
   package NS renames Model_Runner.Framework.Stores;
   use type R.Result_Kind;

   function U (Value : String) return Text renames To_Unbounded_String;

   function Run (Program, Directory : String; Args : P.String_Vectors.Vector) return String is
      Reply : P.Execution_Result;
   begin
      P.Execute
        ((Executable => U (Program), Working_Directory => U (Directory), Arguments => Args,
          Environment => [U ("PATH=/usr/bin:/bin"), U ("GIT_CONFIG_NOSYSTEM=1"), U ("GIT_CONFIG_GLOBAL=/dev/null"),
                          U ("GIT_OPTIONAL_LOCKS=0"), U ("GIT_NO_LAZY_FETCH=1"), U ("GIT_ALLOW_PROTOCOL=")],
          others => <>), Reply);
      Require (Reply.Started and then not Reply.Timed_Out and then not Reply.Cancelled
               and then not Reply.Output_Exceeded and then Reply.Exit_Status = 0, "backup check failed: " & Program);
      return To_String (Reply.Standard_Output);
   end Run;

   function Discover (Data : Ada_Quality_Summary.Repository.Snapshot) return Projects is
      Rows : constant Ada_Quality.Reporting.Project_Vectors.Vector :=
        Ada_Quality_Summary.Repository.Projects (Data, Include_Removed => False);
      Store : NS.Store;
      Status : Model_Runner.Errors.Error_Info;
   begin
      Require (Natural (Rows.Length) in 1 .. 64, "missing or excessive native project set");
      return Result : Projects (1 .. Natural (Rows.Length)) do
         for Index in Result'Range loop
            Check_Path (To_String (Rows (Index).Path));
            NS.Open_To_Read (Store, To_String (Rows (Index).Path), Status);
            Require (Model_Runner.Errors.Is_Ok (Status), "cannot open registered native state");
            Result (Index) := (Rows (Index).Path, U (NS.Project_Id (Store)));
            NS.Close (Store);
         end loop;
      end return;
   exception
      when others =>
         NS.Close (Store);
         raise;
   end Discover;

   procedure Check_Evidence
     (Sources : Bindings; Data : Ada_Quality_Summary.Repository.Snapshot;
      Registered : Projects; Runner : String; Maximum_Items : Positive;
      Count : out Natural) is separate;

   function Number (Index : Positive) return String is (Ada.Strings.Fixed.Trim (Index'Image, Ada.Strings.Both));

   procedure Check_Git (Directory : String) is
      Flag : constant Text := U ("--git-dir=" & Directory);
      Head : constant String := Run ("/usr/bin/git", Directory, [Flag, U ("rev-parse"), U ("--verify"),
                                                                U ("HEAD^{commit}")]);
   begin
      Require (Head'Length = 41 and then Run ("/usr/bin/git", Directory,
               [Flag, U ("fsck"), U ("--full"), U ("--strict"), U ("--no-dangling")]) = "",
               "incomplete or unsupported staged Git repository");
   end Check_Git;

   procedure Check_Contracts is
      type Positive_List is array (Positive range <>) of Positive;
   begin
      for Version of Positive_List'([C.Contract_Version, A.Contract_Version, I.Contract_Version,
                                      N.Contract_Version, S.Contract_Version])
      loop
         Require (Version = 1, "unsupported snapshot contract");
      end loop;
   end Check_Contracts;

   function Gather
     (Sources : Bindings; Provided : Projects; Runner, Destination : String; Required : Requirements;
      Stage : not null access procedure (Path, Name : String; Expected : Member);
      Maximum_Items : Positive := 100_000;
      Maximum_Bytes : Byte_Count := 64 * 1_024 ** 3) return Inventory
   is
      Automatic : constant Boolean := Destination /= "";
      function Path (Who : Owner) return String is (To_String (Sources (Who).Path));
      function Id (Who : Owner) return String is (To_String (Sources (Who).Identity));
      function State (Project : Binding) return String is
        (To_String (Project.Path) & "/" & Model_Runner.Framework.State_Directory);
      Projects_Seen : Paths.Set;
      Seen : array (External_Role) of Boolean := [others => False];
      Supplied : Paths.Set;
      Result : Inventory;

      procedure Collect_Held (Data : Ada_Quality_Summary.Repository.Snapshot) is
         Registered : constant Projects := (if Automatic then Discover (Data) else Provided);
         procedure Scan (First : Boolean) is
            Collected : Members.Map;
            Total : Byte_Count := 0;

            procedure Visit (Source, Name : String; Kind : Role; Depth : Natural := 0; Digest : String := "") is
               Value : Member;
            begin
               Require (Depth <= 64 and then Natural (Collected.Length) < Maximum_Items,
                        "backup depth or item limit exceeded");
               Check_Path (Source);
               if (Kind = Native_State or else (Automatic and then Kind = Git_Objects))
                 and then D.Kind (Source) = D.Directory then
                  Value := (Kind, True, Permissions (Source), 0, Null_Unbounded_String);
               else
                  Value := Inspect (Source, Kind, Maximum_Bytes - Total);
                  Require (Digest = "" or else Value.SHA256 = Digest, "backup input digest mismatch: " & Name);
                  Total := Total + Value.Bytes;
               end if;
               Collected.Insert (Name, Value);
               if First then
                  Stage (Source, Name, Value);
               elsif Automatic then
                  declare
                     Target : constant String := Destination & "/" & Name;
                  begin
                     Check_Path (Target);
                     if Value.Directory then
                        Require (D.Kind (Target) = D.Directory, "missing staged directory");
                     else
                        Require (Inspect (Target, Kind, Value.Bytes) = Value, "staged copy mismatch");
                     end if;
                  end;
               end if;
               if Value.Directory then
                  declare
                     package Listing renames Hostkit.Directory_Listing;
                     Entries : Listing.Entry_Vectors.Vector;
                  begin
                     Require (Listing.List (Source, Entries), "unreadable workflow directory");
                     Require (Natural (Entries.Length) <= Maximum_Items - Natural (Collected.Length),
                              "workflow exceeds backup item bound");
                     for Child of Entries loop
                        Require (Child.Kind in Listing.Directory | Listing.Regular_File,
                                 "unsupported workflow member: " & Child.Name);
                        Visit (Source & "/" & Child.Name, Name & "/" & Child.Name, Kind, Depth + 1);
                     end loop;
                  end;
               end if;
            end Visit;
         begin
            Visit (Path (Coordinator), "databases/coordinator", Coordinator_DB);
            Visit (Path (Assessment), "databases/assessment", Assessment_DB);
            Visit (Path (Improvement), "databases/improvement", Improvement_DB);
            for Index in Registered'Range loop
               Visit (State (Registered (Index)),
                      "workflows/" & Ada.Strings.Fixed.Trim (Positive'Image (Index - Registered'First + 1),
                                                            Ada.Strings.Both), Native_State);
            end loop;
            if Automatic then
               for Index in Registered'Range loop
                  declare
                     Root : constant String := To_String (Registered (Index).Path) & "/.git";
                     Prefix : constant String := "git/" & Number (Index);
                     procedure Include (Name : String; Optional : Boolean := False) is
                        File : constant String := Root & "/" & Name;
                     begin
                        if not Optional or else D.Exists (File) or else Hostkit.Fs.Is_Link (File) then
                           Visit (File, Prefix & "/" & Name, Git_Objects);
                        end if;
                     end Include;
                  begin
                     Check_Path (Root);
                     for Name of F.Name_Lists.Vector'
                       (["objects/info/alternates", "objects/info/http-alternates", "shallow",
                         "info/grafts", "commondir"])
                     loop
                        Require (not D.Exists (Root & "/" & Name) and then not Hostkit.Fs.Is_Link (Root & "/" & Name),
                                 "unsupported Git indirection or incomplete history");
                     end loop;
                     Include ("HEAD");
                     Include ("objects");
                     Include ("refs");
                     for Name of F.Name_Lists.Vector' (["packed-refs", "index", "logs", "worktrees"]) loop
                        Include (Name, Optional => True);
                     end loop;
                  end;
               end loop;
            end if;
            for Index in Required'Range loop
               declare
                  Input : Requirement renames Required (Index);
                  Name : constant String := Input.Kind'Image & "/"
                    & Ada.Strings.Fixed.Trim (Positive'Image (Index - Required'First + 1), Ada.Strings.Both);
               begin
                  Visit (To_String (Input.Path), Name, Input.Kind, Digest => To_String (Input.SHA256));
               end;
            end loop;
            if First then
               Result.Bytes := Total;
               Result.Items.Move (Collected);
            else
               Require (Result.Items = Collected and then Total = Result.Bytes, "backup inputs changed while staging");
            end if;
         end Scan;

         --  Each frame retains one limited guard. Failure at any depth unwinds every earlier acquisition.
         procedure Hold_Project (Index : Positive) is
            Project : Binding renames Registered (Index);
            Guard : constant N.Guard := N.Hold (To_String (Project.Path), To_String (Project.Identity));
         begin
            Require (N.Ready (Guard) and then N.Schema_Version (Guard) = 1
                     and then N.Location (Guard) = Project.Path, "unsupported native snapshot");
            Result.Native.Append
              (Descriptor'(Project.Identity, To_Unbounded_String (N.Snapshot_Identity (Guard)),
                           N.Schema_Version (Guard), N.Generation (Guard)));
            if Index = Registered'Last then
               if Automatic then
                  Check_Evidence (Sources, Data, Registered, Runner, Maximum_Items, Result.Verified_Exports);
                  Result.Evidence_Checked := True;
               end if;
               Scan (True);
               if Automatic then
                  for J in Registered'Range loop
                     Check_Git (Destination & "/git/" & Number (J));
                  end loop;
               end if;
               Scan (False);
            else
               Hold_Project (Index + 1);
            end if;
         end Hold_Project;
      begin
         Require (Registered'Length in 1 .. 64, "missing or excessive native project set");
         for Project of Registered loop
            Check_Path (To_String (Project.Path));
            Require (Length (Project.Identity) > 0 and then not Projects_Seen.Contains (To_String (Project.Identity))
                     and then not Supplied.Contains (To_String (Project.Path)), "ambiguous native project");
            Projects_Seen.Insert (To_String (Project.Identity));
            Supplied.Insert (To_String (Project.Path));
         end loop;
         for Input of Required loop
            declare
               File : constant String := To_String (Input.Path);
               Hash : constant String := To_String (Input.SHA256);
            begin
               Check_Path (File);
               Require (not Supplied.Contains (File)
                        and then (for all Project of Registered =>
                                    Ada.Strings.Fixed.Index (File, State (Project) & "/") /= 1)
                        and then Hash'Length = 64 and then (for all Ch of Hash => Ch in '0' .. '9' | 'a' .. 'f'),
                        "duplicate backup input or invalid digest");
               Supplied.Insert (File);
               Seen (Input.Kind) := True;
            end;
         end loop;
         Require (Seen (Configuration) and then Seen (Policy)
                  and then (Automatic or else (Seen (Git_Objects) and then Seen (Candidate_Evidence))),
                  "missing mandatory backup role");
         Hold_Project (Registered'First);
      end Collect_Held;
   begin
      Check_Contracts;
      Require (Required'Length <= Maximum_Items, "excessive backup requirements");
      for Who in Owner loop
         Check_Path (Path (Who));
         Require (Id (Who) /= "" and then not Supplied.Contains (Path (Who)), "ambiguous backup owner");
         Supplied.Insert (Path (Who));
      end loop;
      declare
         CG : constant C.Guard := C.Hold (Path (Coordinator), Id (Coordinator));
         AG : constant A.Guard := A.Hold (Path (Assessment), Id (Assessment));
         IG : constant I.Guard := I.Hold (Path (Improvement), Id (Improvement));
         Data : constant Ada_Quality_Summary.Repository.Snapshot := S.Load (AG);
      begin
         Require (C.Ready (CG) and then S.Ready (AG) and then I.Ready (IG)
                  and then C.Schema_Version (CG) = 3 and then A.Schema_Version (AG) = 8
                  and then I.Schema_Version (IG) = 8
                  and then C.Location (CG) = Path (Coordinator) and then A.Location (AG) = Path (Assessment)
                  and then I.Location (IG) = Path (Improvement)
                  and then Ada_Quality_Summary.Repository.Identity (Data) = S.Snapshot_Identity (AG),
                  "invalid coordinated snapshot");
         Result.Sources :=
           [Coordinator => (Sources (Coordinator).Identity, To_Unbounded_String (C.Snapshot_Identity (CG)),
                            C.Schema_Version (CG), C.Generation (CG)),
            Assessment => (Sources (Assessment).Identity, To_Unbounded_String (A.Snapshot_Identity (AG)),
                           A.Schema_Version (AG), A.Generation (AG)),
            Improvement => (Sources (Improvement).Identity, To_Unbounded_String (I.Snapshot_Identity (IG)),
                            I.Schema_Version (IG), I.Generation (IG))];
         Collect_Held (Data);
      end;
      return Result;
   end Gather;

   function Collect
     (Sources : Bindings; Registered : Projects; Required : Requirements;
      Stage : not null access procedure (Path, Name : String; Expected : Member);
      Maximum_Items : Positive := 100_000;
      Maximum_Bytes : Byte_Count := 64 * 1_024 ** 3) return Inventory is
   begin
      return Gather (Sources, Registered, "", "", Required, Stage, Maximum_Items, Maximum_Bytes);
   end Collect;

   procedure Transfer (Source, Target : String; Expected : Member) is
      Input, Output : IO.File_Type;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. 65_536);
      Last : Ada.Streams.Stream_Element_Offset;
      Remaining : Byte_Count := Expected.Bytes;
   begin
      IO.Open (Input, IO.In_File, Source, Form => "shared=no");
      IO.Create (Output, IO.Out_File, Target);
      while not IO.End_Of_File (Input) loop
         IO.Read (Input, Buffer, Last);
         Require (Last > 0 and then Byte_Count (Last) <= Remaining, "source grew while copying");
         IO.Write (Output, Buffer (1 .. Last));
         Remaining := Remaining - Byte_Count (Last);
      end loop;
      IO.Close (Input);
      IO.Close (Output);
      Require (Remaining = 0 and then M.Set_Exact_Permissions (Target, Expected.Mode), "incomplete staged file");
   exception
      when others =>
         if IO.Is_Open (Input) then IO.Close (Input); end if;
         if IO.Is_Open (Output) then IO.Close (Output); end if;
         raise;
   end Transfer;

   function Stage_Private
     (Sources : Bindings; Inputs : Requirements; Runner, Destination : String;
      Maximum_Items : Positive; Maximum_Bytes : Byte_Count; Pinned : M.Entry_Identity) return Inventory is
      Parent : constant String := D.Containing_Directory (Destination);
      Created : M.Entry_Identity;
      use type M.Entry_Identity;

      procedure Copy (Path, Name : String; Expected : Member) is
         Target : constant String := Destination & "/" & Name;
      begin
         Require (M.Entry_Identity_Of (Destination) = Created, "staging directory replaced");
         if Pinned.Available then
            declare
               Source : constant M.Entry_Identity := M.Entry_Identity_Of (Path);
            begin
               Require (Source.Available and then Source.Volume /= Pinned.Volume, "backup would copy its own volume");
            end;
         end if;
         D.Create_Path (D.Containing_Directory (Target));
         if Expected.Directory then
            D.Create_Directory (Target);
         else
            Transfer (Path, Target, Expected);
         end if;
      end Copy;
   begin
      Check_Path (Parent);
      Check_Path (Runner);
      Require ((not Pinned.Available or else Pinned = M.Entry_Identity_Of (Parent))
               and then M.Private_To_Current_User (Parent) and then D.Kind (Parent) = D.Directory
               and then Destination = Parent & "/" & D.Simple_Name (Destination)
               and then D.Simple_Name (Destination) not in "." | ".."
               and then (for all Input of Inputs => Input.Kind in Configuration | Policy),
               "unsafe backup destination or invalid portfolio inputs");
      Require (Hostkit.Fs.Create_Directory (Destination), "backup staging directory already exists or unavailable");
      Created := M.Entry_Identity_Of (Destination);
      Require (Created.Available and then (not Pinned.Available or else Created.Volume = Pinned.Volume)
               and then Hostkit.Fs.Make_Private (Destination)
               and then M.Private_To_Current_User (Destination), "cannot secure staging directory");
      return Gather (Sources, [], Runner, Destination, Inputs, Copy'Access, Maximum_Items, Maximum_Bytes);
   exception
      when others =>
         if Created.Available and then M.Entry_Identity_Of (Destination) = Created then
            D.Delete_Tree (Destination);
         end if;
         raise;
   end Stage_Private;

   function Stage_Portfolio
     (Sources : Bindings; Inputs : Requirements; Runner, Destination : String;
      Maximum_Items : Positive := 100_000;
      Maximum_Bytes : Byte_Count := 64 * 1_024 ** 3) return Inventory is
   begin
      return Stage_Private (Sources, Inputs, Runner, Destination, Maximum_Items, Maximum_Bytes, (others => <>));
   end Stage_Portfolio;

   function Stage_Configured
     (Config_Path, Deployment, UUID_Path, Leaf : String; Sources : Bindings) return Inventory is
      Settings : Quality_Manager.Config.Settings;
      Status : R.Operation_Result;
      function Input (Kind : External_Role; Path : Text) return Requirement is
      begin
         Check_Path (To_String (Path));
         return (Kind, Path, Inspect (To_String (Path), Kind, 16 * 1_024 ** 2).SHA256);
      end Input;
      Config : constant Requirement := Input (Configuration, U (Config_Path));
      UUID : constant Requirement := Input (Configuration, U (UUID_Path));
      function Find (Flag, Path : String) return String is
        (Run ("/usr/bin/findmnt", "/", [U ("-rn"), U ("-o"), U ("UUID"), U (Flag), U (Path)]));
   begin
      Quality_Manager.Config.Load_Production (Config_Path, Deployment, Settings, Status);
      Require (Status.Kind = R.Success and then Settings.Coordinator_Database = Sources (Coordinator).Path
               and then Settings.Quality_Database = Sources (Assessment).Path
               and then Settings.Improve_State = Sources (Improvement).Path, "configuration or binding mismatch");
      Require (Leaf'Length in 1 .. 128 and then (for all Ch of Leaf => Ch in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9'
                                                 | '-' | '_'), "invalid backup leaf");
      declare
         Parent : constant String := To_String (Settings.Production.Backup_Directory);
         Mount : constant String := D.Containing_Directory (Parent);
         Pinned : constant M.Entry_Identity := M.Entry_Identity_Of (Parent);
         Actual : constant String := Find ("--mountpoint", Mount);
      begin
         Require (Pinned.Available and then Mount /= "/"
                  and then Actual'Length = 37 and then Actual (Actual'Last) = ASCII.LF
                  and then GNAT.SHA256.Digest (Actual) = UUID.SHA256 and then Find ("--target", Parent) = Actual,
                  "missing or unexpected backup volume");
         return Stage_Private
           (Sources, [Config, UUID, Input (Policy, Settings.Quality_Policy),
                      Input (Configuration, Settings.Improve_Config)],
            To_String (Settings.Model_Runner_Executable), Parent & "/" & Leaf, 100_000, 64 * 1_024 ** 3, Pinned);
      end;
   end Stage_Configured;
   package body Publication is separate;
end QM_Backup_Inventory;
