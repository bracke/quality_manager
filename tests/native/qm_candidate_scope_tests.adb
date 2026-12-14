with Ada.Calendar;
with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Hostkit.FS;
with Hostkit.Metadata;
with Improve.Model;
with Improve.Storage;
with Interfaces;
with Quality_Manager.Protection;
with QM_Candidate_Scope;

--  Real public Improve stores with simulated trusted inventory metadata and actual fixture bytes/modes.
--  This component test supplies no native-candidate, real-model or production qualification.
procedure QM_Candidate_Scope_Tests is
   package C renames Quality_Manager.Protection;
   package S renames QM_Candidate_Scope;
   use type Ada.Calendar.Time;
   use type Ada.Streams.Stream_Element_Offset;
   use type Interfaces.Unsigned_64;
   Root : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-candidate-scope-");
   Original_Root : constant String := Root & "/original";
   Proposed_Root : constant String := Root & "/proposed";
   State_Path : constant String := Root & "/state.db";
   Plan : Improve.Model.Plan_Revision;
   Store : Improve.Storage.Store;
   Original, Proposed, Absent : C.Inventory;
   Content, Task_Id, First_Identity : Unbounded_String;

   procedure Put (Path, Value : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Value);
      Ada.Text_IO.Close (File);
   end Put;

   function File_Digest (Path : String) return String is
      File : Ada.Streams.Stream_IO.File_Type;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. 16_384);
      Last : Ada.Streams.Stream_Element_Offset;
      Text : String (1 .. Buffer'Length);
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
   begin
      Ada.Streams.Stream_IO.Open (File, Ada.Streams.Stream_IO.In_File, Path);
      while not Ada.Streams.Stream_IO.End_Of_File (File) loop
         Ada.Streams.Stream_IO.Read (File, Buffer, Last);
         for Index in 1 .. Last loop Text (Integer (Index)) := Character'Val (Buffer (Index)); end loop;
         GNAT.SHA256.Update (Hash, Text (1 .. Integer (Last)));
      end loop;
      Ada.Streams.Stream_IO.Close (File);
      return GNAT.SHA256.Digest (Hash);
   end File_Digest;

   function Capture (Path : String) return C.Inventory is
      Value : C.Inventory := (Version => 2, Source_Identity => To_Unbounded_String ("component-source"),
                              Manifest_Digest => To_Unbounded_String (GNAT.SHA256.Digest ("fixture")), others => <>);
      type Names is array (Positive range <>) of Unbounded_String;
      Paths : constant Names := [To_Unbounded_String ("src/allowed.adb"), To_Unbounded_String ("src/created.adb"),
                                 To_Unbounded_String ("src/other.adb")];
   begin
      for Name of Paths loop
         declare
            Full : constant String := Path & '/' & To_String (Name);
            Available : Boolean;
            Bits : Interfaces.Unsigned_64;
         begin
            if Ada.Directories.Exists (Full) then
               Bits := Interfaces.Unsigned_64 (Hostkit.Metadata.File_Permission_Bits (Full, Available)) and 8#111#;
               pragma Assert (Available);
               Value.Files.Append
                 (C.File_Entry'(Path => Name, SHA256 => To_Unbounded_String (File_Digest (Full)),
                                Size => Interfaces.Unsigned_64 (Ada.Directories.Size (Full)),
                                Executable => Bits /= 0, Executable_Bits => Natural (Bits), others => <>));
            end if;
         end;
      end loop;
      return Value;
   end Capture;

   function State_Digest return String is (File_Digest (State_Path));

   function Inspect return S.Report is
     (S.Inspect (State_Path, To_String (Plan.Plan_Id), Plan.Revision,
                 To_String (Content), To_String (Task_Id), Original, Proposed));

   procedure Check (Permitted : Boolean; Changes, Rejected : Natural) is
      Before : constant String := State_Digest;
      Time : constant Ada.Calendar.Time := Ada.Directories.Modification_Time (State_Path);
      Report : constant S.Report := Inspect;
   begin
      pragma Assert (S.Accepted (Report) = Permitted);
      pragma Assert (S.Changed_Files (Report) = Changes);
      pragma Assert (Natural (S.Rejected_Paths (Report).Length) = Rejected);
      pragma Assert (S.Identity (Report)'Length = 64);
      pragma Assert (S.Contract (Report) = Improve.Model.Effective_Task_Contract_Fingerprint (Plan, Task_Id));
      pragma Assert (State_Digest = Before and then Ada.Directories.Modification_Time (State_Path) = Time);
   end Check;

   procedure Refuses (State, Plan_Id, Expected, Task_Value : String; Revision : Positive;
                      Before, After : C.Inventory) is
      Rejected : Boolean := False;
   begin
      begin
         declare
            Report : constant S.Report := S.Inspect (State, Plan_Id, Revision, Expected, Task_Value, Before, After);
            pragma Unreferenced (Report);
         begin
            null;
         end;
      exception
         when S.Inspection_Error | Improve.Data_Error | Improve.Dependency_Error => Rejected := True;
      end;
      pragma Assert (Rejected);
   end Refuses;

   procedure Seed is
      Task_Value : Improve.Model.Task_Specification :=
        (Id => To_Unbounded_String ("DRAFT-1"), Title => To_Unbounded_String ("Scope fixture"),
         Category => To_Unbounded_String ("remediation"), Goal => To_Unbounded_String ("Check exact scope"),
         Problem => To_Unbounded_String ("Substitution must fail"), Evidence => To_Unbounded_String ("fixture"),
         Scope => To_Unbounded_String ("declared files"), Out_Of_Scope => To_Unbounded_String ("all other files"),
         Requirements => To_Unbounded_String ("scope"), Acceptance => To_Unbounded_String ("exact scope"),
         Verification => To_Unbounded_String ("owner captures"), Requires_Review => False, others => <>);
   begin
      Plan.Project := (1, To_Unbounded_String ("scope"), To_Unbounded_String (Original_Root),
                       To_Unbounded_String (Root & "/quality.db"));
      Plan.Baseline := (1, 1, To_Unbounded_String ("source"), To_Unbounded_String ("policy"),
                        To_Unbounded_String ("toolchain"), To_Unbounded_String ("evidence"),
                        To_Unbounded_String ("snapshot"));
      Plan.Working_Source_Id := To_Unbounded_String ("working");
      Plan.Planner_Id := To_Unbounded_String ("planner");
      Plan.Review_Status := To_Unbounded_String ("not-required");
      Plan.Fingerprint := To_Unbounded_String (Improve.Stable_Digest ("scope fixture"));
      Task_Value.Relevant_Files.Append (To_Unbounded_String ("src/allowed.adb"));
      Task_Value.Relevant_Files.Append (To_Unbounded_String ("src/created.adb"));
      Plan.Tasks.Append (Task_Value);
      Improve.Storage.Open (Store, State_Path, Writable => True);
      Plan := Improve.Storage.Save (Store, Plan).Plan;
      Improve.Storage.Close (Store);
      Content := To_Unbounded_String (Improve.Model.Plan_Content_Fingerprint (Plan));
      Task_Id := Plan.Tasks.First_Element.Id;
   end Seed;

   procedure Check_Changes is
   begin
      Check (True, 0, 0);
      First_Identity := To_Unbounded_String (S.Identity (Inspect));
      pragma Assert (S.Identity (Inspect) = To_String (First_Identity));
      Put (Proposed_Root & "/src/allowed.adb", "Y");
      Proposed := Capture (Proposed_Root);
      Check (True, 1, 0);
      pragma Assert (S.Identity (Inspect) /= To_String (First_Identity));
      Put (Proposed_Root & "/src/created.adb", "new");
      Proposed := Capture (Proposed_Root);
      Check (True, 2, 0);
      Ada.Directories.Delete_File (Proposed_Root & "/src/created.adb");
      Ada.Directories.Delete_File (Proposed_Root & "/src/allowed.adb");
      Proposed := Capture (Proposed_Root);
      Check (True, 1, 0);
      Put (Proposed_Root & "/src/allowed.adb", "X");
      Put (Proposed_Root & "/src/other.adb", "changed");
      Proposed := Capture (Proposed_Root);
      Check (False, 1, 1);
      Put (Proposed_Root & "/src/other.adb", "unchanged");
   end Check_Changes;

   procedure Check_Modes is
   begin
      pragma Assert (Hostkit.Metadata.Set_Permissions (Original_Root & "/src/allowed.adb", 8#751#));
      pragma Assert (Hostkit.Metadata.Set_Permissions (Proposed_Root & "/src/allowed.adb", 8#750#));
      Original := Capture (Original_Root);
      Proposed := Capture (Proposed_Root);
      Check (True, 1, 0);
      pragma Assert (Hostkit.Metadata.Set_Permissions (Original_Root & "/src/other.adb", 8#751#));
      pragma Assert (Hostkit.Metadata.Set_Permissions (Proposed_Root & "/src/other.adb", 8#750#));
      Original := Capture (Original_Root);
      Proposed := Capture (Proposed_Root);
      Check (False, 2, 1);
   end Check_Modes;

   procedure Check_Refusals is
      Id : constant String := To_String (Plan.Plan_Id);
      Task_Value : constant String := To_String (Task_Id);
      Expected : constant String := To_String (Content);
      Invalid : C.Inventory := Original;
   begin
      Refuses (State_Path, Id, Expected, Task_Value, Plan.Revision, Absent, Proposed);
      Refuses (State_Path, Id, Expected, Task_Value, Plan.Revision, Original, Absent);
      Refuses (State_Path, Id, "wrong-content", Task_Value, Plan.Revision, Original, Proposed);
      Refuses (State_Path, Id, Expected, "missing-task", Plan.Revision, Original, Proposed);
      Refuses (State_Path, Id, Expected, Task_Value, Plan.Revision + 1, Original, Proposed);
      Refuses (State_Path, "missing-plan", Expected, Task_Value, Plan.Revision, Original, Proposed);
      Refuses (Root & "/missing.db", Id, Expected, Task_Value, Plan.Revision, Original, Proposed);
      pragma Assert (not Ada.Directories.Exists (Root & "/missing.db"));
      Invalid.Version := 1;
      Refuses (State_Path, Id, Expected, Task_Value, Plan.Revision, Invalid, Proposed);
      Invalid.Version := 2;
      Invalid.Manifest_Digest := Null_Unbounded_String;
      Refuses (State_Path, Id, Expected, Task_Value, Plan.Revision, Original, Invalid);
   end Check_Refusals;

   procedure Check_Exact_Revision is
      Newer : Improve.Model.Plan_Revision := Plan;
      Changed : Improve.Model.Task_Specification := Newer.Tasks.First_Element;
   begin
      Changed.Relevant_Files.Clear;
      Changed.Relevant_Files.Append (To_Unbounded_String ("src/other.adb"));
      Newer.Tasks.Replace_Element (1, Changed);
      Newer.Fingerprint := To_Unbounded_String (Improve.Stable_Digest ("newer scope fixture"));
      Improve.Storage.Open (Store, State_Path, Writable => True);
      Newer := Improve.Storage.Save (Store, Newer).Plan;
      Improve.Storage.Close (Store);
      pragma Assert (Newer.Revision > Plan.Revision);
      Check (False, 2, 1);
      Refuses (State_Path, To_String (Plan.Plan_Id), Improve.Model.Plan_Content_Fingerprint (Newer),
               To_String (Task_Id), Plan.Revision, Original, Proposed);
   end Check_Exact_Revision;

   procedure Check_Absent is
      type Getter is (Get_Accepted, Get_Changes, Get_Paths, Get_Contract, Get_Identity);
      Empty : S.Report;
      Rejected : Boolean;
      Flag : Boolean;
      Count : Natural;
      Text : Unbounded_String;
      Paths : Improve.Model.UString_Vectors.Vector;
      pragma Unreferenced (Flag, Count, Text, Paths);
   begin
      for Operation in Getter loop
         Rejected := False;
         begin
            case Operation is
               when Get_Accepted => Flag := S.Accepted (Empty);
               when Get_Changes => Count := S.Changed_Files (Empty);
               when Get_Paths => Paths := S.Rejected_Paths (Empty);
               when Get_Contract => Text := To_Unbounded_String (S.Contract (Empty));
               when Get_Identity => Text := To_Unbounded_String (S.Identity (Empty));
            end case;
         exception
            when S.Inspection_Error => Rejected := True;
         end;
         pragma Assert (Rejected);
      end loop;
   end Check_Absent;

   procedure Seed_Files (Directory : String) is
   begin
      Ada.Directories.Create_Path (Directory & "/src");
      Put (Directory & "/src/allowed.adb", "X");
      Put (Directory & "/src/other.adb", "unchanged");
   end Seed_Files;
begin
   Check_Absent;
   Seed_Files (Original_Root);
   Seed_Files (Proposed_Root);
   Seed;
   Original := Capture (Original_Root);
   Proposed := Capture (Proposed_Root);
   Check_Changes;
   Check_Modes;
   Check_Refusals;
   Check_Exact_Revision;
   Ada.Text_IO.Put_Line ("candidate scope actual owner component checks PASS");
   Ada.Directories.Delete_Tree (Root);
end QM_Candidate_Scope_Tests;
