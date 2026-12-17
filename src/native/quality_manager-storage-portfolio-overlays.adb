with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.SHA256;
with Hostkit.Fs;
with Ada_Quality.Bounded_Files;
with Ada_Quality.Checks;
with Ada_Quality.Resource_Limits;

package body Quality_Manager.Storage.Portfolio.Overlays is
   package D renames Ada.Directories;
   package W renames Ada_Quality.Workspaces;
   package Candidates renames Ada_Quality.Candidate_Sources;
   function S (V : Text) return String renames To_String;
   procedure Require (Condition : Boolean) is
   begin
      if not Condition then raise Unavailable with "unverified candidate dependency overlay"; end if;
   end Require;

   function Path (Item : Workspace) return String is (W.Path (Item.Stage));

   procedure Cleanup (Item : in out Workspace) is
   begin
      W.Cleanup (Item.Stage);
      Item.Target := Null_Unbounded_String;
      Item.Candidate := Candidates.No_Candidate;
      Item.Original := (Context => AQ.Production, others => <>);
      Item.Staged := (Context => AQ.Production, others => <>);
   end Cleanup;

   procedure Verify (Item : Workspace) is
      Lock : Capture_Lock;
      pragma Unreferenced (Lock);
   begin
      Require (W.Is_Active (Item.Stage) and then Length (Item.Target) > 0
               and then AQ.Current (Item.Original) and then AQ.Current (Item.Staged)
               and then Candidates.Is_Current (Item.Candidate));
      Candidates.Verify_Staged (Item.Candidate, S (Item.Target));
   exception
      when Candidates.Incompatible_Candidate | AQ.Unavailable => raise Unavailable;
   end Verify;

   procedure Prepare
     (Item : in out Workspace; Consumer : AQ.Inventory; Crate, Expected_Source, Expected_Candidate : String;
      Subject : Candidates.View) is
      Lock : Capture_Lock;
      pragma Unreferenced (Lock);
      Root : constant String := S (Consumer.Root);
      Registered : constant String := Candidates.Registered_Path (Subject);
      Match : Natural := 0;
      function Manifest (Directory : String) return String is
        (GNAT.SHA256.Digest (Ada_Quality.Bounded_Files.Read
           (Directory & "/alire.toml", Ada_Quality.Resource_Limits.Maximum_File_Bytes)));
   begin
      Cleanup (Item);
      Require (Expected_Candidate'Length = 64 and then Candidates.Identity (Subject) = Expected_Candidate
               and then AQ.Current (Consumer) and then Candidates.Is_Current (Subject));
      for J in 1 .. Consumer.Dependencies.Last_Index loop
         declare
            Edge : constant AQ.Dependency := Consumer.Dependencies (J);
         begin
            if Edge.Origin /= AQ.Release_Archive then
               Require (Edge.Origin = AQ.Local_Link and then
                        D.Containing_Directory (S (Edge.Location)) = D.Containing_Directory (Root));
            end if;
            if Edge.Crate = Crate then
               Require (Match = 0 and then Edge.Origin = AQ.Local_Link and then Edge.Location = Registered
                        and then Edge.Source_Identity = Expected_Source);
               Match := J;
            end if;
         end;
      end loop;
      Require (Match > 0 and then Manifest (Registered) = Manifest (Candidates.Source_Path (Subject)));
      W.Prepare (Item.Stage, Root, "dependency-overlay");
      declare
         Target : constant String := W.Scratch_Path (Item.Stage, D.Simple_Name (Registered));
         Before : constant AQ.Inventory := AQ.Inspect (Path (Item), Consumer.Context);
      begin
         Require (Before.Lock_SHA256 = Consumer.Lock_SHA256 and then Before.Manifest_SHA256 = Consumer.Manifest_SHA256
                  and then Ada_Quality.Checks.Source_Fingerprint (Root) =
                    Ada_Quality.Checks.Source_Fingerprint (Path (Item))
                  and then Before.Dependencies.Last_Index = Consumer.Dependencies.Last_Index
                  and then Hostkit.Fs.Canonical_Path (Target) = Target and then Target /= Registered
                  and then Target /= Path (Item));
         for J in 1 .. Before.Dependencies.Last_Index loop
            declare
               Edge : constant AQ.Dependency := Consumer.Dependencies (J);
            begin
               Require (Before.Dependencies (J).Crate = Edge.Crate);
               if Edge.Origin = AQ.Local_Link then
                  Require (Before.Dependencies (J).Location =
                             W.Scratch_Path (Item.Stage, D.Simple_Name (S (Edge.Location))));
               end if;
            end;
         end loop;
         --  Target is the verified private sibling created by Prepare, never an input path.
         D.Delete_Tree (Target);
         D.Create_Directory (Target);
         Candidates.Copy_Into (Subject, Target);
         Item.Staged := AQ.Inspect (Path (Item), Consumer.Context);
         Require (Item.Staged.Source_Identity = Before.Source_Identity
                  and then Item.Staged.Dependencies (Match).Location = Target
                  and then Item.Staged.Dependencies (Match).Crate = Crate
                  and then Item.Staged.Manifest_SHA256 = Consumer.Manifest_SHA256
                  and then Item.Staged.Lock_SHA256 = Consumer.Lock_SHA256
                  and then AQ.Current (Consumer) and then Candidates.Is_Current (Subject));
         Candidates.Verify_Staged (Subject, Target);
         Item.Original := Consumer;
         Item.Target := To_Unbounded_String (Target);
         Item.Candidate := Subject;
      end;
   exception
      when others =>
         Cleanup (Item);
         raise Unavailable with "candidate dependency staging failed";
   end Prepare;
end Quality_Manager.Storage.Portfolio.Overlays;
