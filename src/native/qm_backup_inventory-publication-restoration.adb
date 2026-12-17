with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;
with Improve.Model;

separate (QM_Backup_Inventory.Publication)
package body Restoration is
   package Repo renames Ada_Quality_Summary.Repository;

   procedure Validate
     (Root, Runner : String; Sources : Bindings; Registered : Projects; Data : Inventory) is
      Local : Bindings := Sources;
      Copies : Projects (1 .. Data.Native.Last_Index);
      Seen : Paths.Set;
      Count : Natural;
      function Path (Who : Owner) return String is (To_String (Local (Who).Path));
      function Id (Who : Owner) return String is (To_String (Local (Who).Identity));
   begin
      Check_Path (Runner);
      Check_Contracts;
      Require (Registered'Length = Copies'Length, "unsupported project count");
      for Who in Owner loop
         Require (Local (Who).Identity = Data.Sources (Who).Identity, "unexpected database identity");
         Local (Who).Path := U (Root & "/databases/" &
           (case Who is when Coordinator => "coordinator", when Assessment => "assessment",
                        when Improvement => "improvement"));
      end loop;
      declare
         CG : constant C.Guard := C.Hold (Path (Coordinator), Id (Coordinator));
         AG : constant A.Guard := A.Hold (Path (Assessment), Id (Assessment));
         IG : constant I.Guard := I.Hold (Path (Improvement), Id (Improvement));
         View : constant Repo.Snapshot := S.Load (AG);
         Rows : constant Ada_Quality.Reporting.Project_Vectors.Vector := Repo.Projects (View, False);
         Plans : Improve.Storage.Store;
         Store : DB.Store;
         Items : DB.Entity_Vectors.Vector;
         Status : R.Operation_Result;
         procedure Check_Work (Item : DB.Stored_Entity) is
            Work : DB.Schema.Work_Item;
         begin
            DB.Decoding.Decode_Work (Item, Work, Status);
            Require (Status.Kind = R.Success and then Work.Project.Quality_Database_Id = Sources (Assessment).Identity
                     and then Repo.Project (View, Work.Project.Quality_Project_Id).Path = Work.Project.Canonical_Path
                     and then (Work.Baseline_Assessment_Run = 0 or else
                       Repo.Run (View, Work.Baseline_Assessment_Run).Project_Id = Work.Project.Quality_Project_Id),
                     "unresolved assessment work");
            if Length (Work.Improve_Plan_Id) > 0 then
               declare
                  Plan : constant Improve.Model.Plan_Revision := Improve.Storage.Load
                    (Plans, To_String (Work.Improve_Plan_Id), Positive (Work.Improve_Revision));
               begin
                  Require (Plan.Project.Id = Work.Project.Quality_Project_Id
                           and then Plan.Project.Database_Id = Sources (Assessment).Path
                           and then Plan.Project.Path = Work.Project.Canonical_Path
                           and then Plan.Baseline.Run_Id = Work.Baseline_Assessment_Run
                           and then (for some Task_Item of Plan.Tasks => Task_Item.Id = Work.Improve_Task_Id),
                           "unresolved improvement work");
               end;
            else
               Require (Work.Improve_Revision = 0 and then Length (Work.Improve_Task_Id) = 0, "missing plan");
            end if;
         end Check_Work;
      begin
         Require (C.Ready (CG) and then S.Ready (AG) and then I.Ready (IG)
                  and then Repo.Identity (View) = S.Snapshot_Identity (AG)
                  and then Rows.Last_Index = Copies'Length and then Data.Sources = Descriptors'
                    ([Coordinator => (U (C.Identity (CG)), U (C.Snapshot_Identity (CG)),
                                      C.Schema_Version (CG), C.Generation (CG)),
                      Assessment => (U (A.Identity (AG)), U (A.Snapshot_Identity (AG)),
                                     A.Schema_Version (AG), A.Generation (AG)),
                      Improvement => (U (I.Identity (IG)), U (I.Snapshot_Identity (IG)),
                                      I.Schema_Version (IG), I.Generation (IG))]), "snapshot mismatch");
         for J in Copies'Range loop
            declare
               Expected : Binding renames Registered (Registered'First + (J - 1));
               Project : constant String := Root & "/projects/" & Number (J);
               Guard : constant N.Guard := N.Hold (Project, To_String (Expected.Identity));
            begin
               Require (Rows (J).Path = Expected.Path and then N.Ready (Guard)
                        and then Data.Native (J) = Descriptor'(U (N.Identity (Guard)), U (N.Snapshot_Identity (Guard)),
                                                              N.Schema_Version (Guard), N.Generation (Guard)),
                        "native registry or workflow mismatch");
               Seen.Insert (To_String (Expected.Identity));
               Copies (J) := (U (Project), Expected.Identity);
               Check_Git (Project & "/.git");
            end;
         end loop;
         Improve.Storage.Open (Plans, Path (Improvement), Writable => False);
         for Row of Improve.Storage.List_All (Plans) loop
            declare
               Plan : constant Improve.Model.Plan_Revision := Improve.Storage.Load (Plans, To_String (Row.Plan_Id));
            begin
               Require (Plan.Project.Database_Id = Sources (Assessment).Path
                        and then Repo.Project (View, Plan.Project.Id).Path = Plan.Project.Path
                        and then Repo.Run (View, Plan.Baseline.Run_Id).Project_Id = Plan.Project.Id
                        and then (Length (Plan.Native_Project_Id) = 0 or else
                          (for some J in Copies'Range => Rows (J).Id = Plan.Project.Id
                           and then Copies (J).Identity = Plan.Native_Project_Id)), "foreign improvement plan");
            end;
         end loop;
         DB.Open (Store, Path (Coordinator), False, Status, Require_Existing => True);
         Require (Status.Kind = R.Success, "cannot inspect restored work");
         DB.List (Store, DB.Work_Item_Record, Items, 100_000, Status);
         Require (Status.Kind = R.Success, "incomplete work list");
         for Item of Items loop Check_Work (Item); end loop;
         DB.Close (Store, Status);
         Require (Status.Kind = R.Success, "cannot close restored work");
         Improve.Storage.Close (Plans);
         Check_Evidence (Local, View, Copies, Runner, 100_000, Count);
         Require (Count = Data.Verified_Exports, "export count mismatch");
      exception
         when others =>
            DB.Close (Store, Status);
            Improve.Storage.Close (Plans);
            raise;
      end;
   end Validate;

   function Recheck
     (Destination, Leaf, Expected_SHA256, Runner : String; Sources : Bindings;
      Registered : Projects) return Inventory is
   begin
      Check_Leaf (Leaf);
      return Data : constant Inventory := Load (Destination, Leaf, Expected_SHA256, False, True) do
         Validate (Destination, Runner, Sources, Registered, Data);
         Require (Load (Destination, Leaf, Expected_SHA256, False, True) = Data, "restore changed during validation");
      end return;
   exception
      when Refused => raise;
      when others => raise Refused with "cannot validate restored owner state";
   end Recheck;

   function Stage
     (Backup, Expected_SHA256, Runner, Destination : String; Sources : Bindings;
      Registered : Projects) return Inventory is
      Parent : constant String := D.Containing_Directory (Destination);
      Leaf : constant String := D.Simple_Name (Destination);
      Pending : constant String := Parent & "/pending-restore-" & Leaf;
      Base : constant M.Entry_Identity := M.Entry_Identity_Of (Parent);
      Created : M.Entry_Identity;
      Data, Result : Inventory;
      function Separate_From (Path : String) return Boolean is
        (Path'Length > 1 and then Path (Path'First) = '/' and then Parent /= Path
         and then Ada.Strings.Fixed.Index (Parent, Path & "/") /= 1);
      function Target (Cursor : Members.Cursor) return String is
        (Pending & "/" & Restored_Name (Members.Key (Cursor), Members.Element (Cursor), Data.Native.Last_Index));
   begin
      Check_Leaf (Leaf);
      Check_Path (Parent);
      Require (Base.Available and then M.Private_To_Current_User (Parent)
               and then Destination = Parent & "/" & Leaf and then not D.Exists (Destination)
               and then not Hostkit.Fs.Is_Link (Destination) and then Separate_From (D.Containing_Directory (Backup))
               and then (for all Project of Registered => Separate_From (To_String (Project.Path)))
               and then (for all Source of Sources => Separate_From (To_String (Source.Path))),
               "unsafe restoration destination");
      Data := Verify (Backup, Expected_SHA256);
      Require (Hostkit.Fs.Create_Directory (Pending), "restore collision");
      Created := M.Entry_Identity_Of (Pending);
      Require (Created.Available and then Created.Volume = Base.Volume and then Hostkit.Fs.Make_Private (Pending),
               "cannot secure restore staging");
      Transfer (Backup & "/" & File_Name, Pending & "/" & File_Name,
                Inspect (Backup & "/" & File_Name, Configuration, Limit));
      for Cursor in Data.Items.Iterate loop
         declare
            File : constant String := Target (Cursor);
            Value : constant Member := Members.Element (Cursor);
         begin
            Require (Created = M.Entry_Identity_Of (Pending), "restore directory replaced");
            D.Create_Path (D.Containing_Directory (File));
            if Value.Directory then
               D.Create_Directory (File);
            else
               Transfer (Backup & "/" & Members.Key (Cursor), File, Value);
            end if;
         end;
      end loop;
      for Cursor in reverse Data.Items.Iterate loop
         if Members.Element (Cursor).Directory then
            Require (M.Set_Exact_Permissions (Target (Cursor), Members.Element (Cursor).Mode), "directory mode");
         end if;
      end loop;
      Result := Recheck (Pending, D.Simple_Name (Backup), Expected_SHA256, Runner, Sources, Registered);
      Require (Data = Verify (Backup, Expected_SHA256)
               and then Result = Load (Pending, D.Simple_Name (Backup), Expected_SHA256, True, True)
               and then Base = M.Entry_Identity_Of (Parent) and then Created = M.Entry_Identity_Of (Pending),
               "restore inputs changed");
      Move (Pending, Destination);
      Created.Available := False;
      if H.Sync_Directory (Parent) /= H.Synced then raise Durability_Unknown; end if;
      return Result;
   exception
      when others =>
         if Created.Available and then Base = M.Entry_Identity_Of (Parent)
           and then Created = M.Entry_Identity_Of (Pending)
         then
            D.Delete_Tree (Pending);
         end if;
         raise;
   end Stage;
   function Configured
     (Config_Path, Deployment, UUID_Path, Leaf, Expected_SHA256, Destination : String;
      Sources : Bindings; Registered : Projects) return Inventory is
      Settings : Quality_Manager.Config.Settings;
      Status : R.Operation_Result;
      function Find (Flag, Path : String) return String is
        (Run ("/usr/bin/findmnt", "/", [U ("-rn"), U ("-o"), U ("UUID"), U (Flag), U (Path)]));
   begin
      Check_Path (Config_Path);
      Check_Path (UUID_Path);
      Check_Leaf (Leaf);
      Quality_Manager.Config.Load_Production (Config_Path, Deployment, Settings, Status);
      Require (Status.Kind = R.Success and then Settings.Coordinator_Database = Sources (Coordinator).Path
               and then Settings.Quality_Database = Sources (Assessment).Path
               and then Settings.Improve_State = Sources (Improvement).Path, "restore binding mismatch");
      declare
         Parent : constant String := To_String (Settings.Production.Backup_Directory);
         Mount : constant String := D.Containing_Directory (Parent);
         Actual : constant String := Find ("--mountpoint", Mount);
         Source : constant M.Entry_Identity := M.Entry_Identity_Of (Parent);
         Target : constant M.Entry_Identity := M.Entry_Identity_Of (D.Containing_Directory (Destination));
      begin
         Check_Path (Parent);
         Require (Source.Available and then Target.Available and then Source.Volume /= Target.Volume
                  and then Mount /= "/" and then Actual'Length = 37 and then Actual (Actual'Last) = ASCII.LF
                  and then GNAT.SHA256.Digest (Actual) = Inspect (UUID_Path, Configuration, 37).SHA256
                  and then Find ("--target", Parent) = Actual
                  and then M.Entry_Identity_Of (Parent & "/" & Leaf).Volume = Source.Volume,
                  "missing or unexpected recovery volume");
         return Stage (Parent & "/" & Leaf, Expected_SHA256, To_String (Settings.Model_Runner_Executable),
                       Destination, Sources, Registered);
      end;
   end Configured;
end Restoration;
