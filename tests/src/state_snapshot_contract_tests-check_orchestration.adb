with Quality_Manager.Storage.Portfolio.Scheduling;

separate (State_Snapshot_Contract_Tests)
procedure Check_Orchestration (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package G renames C.Portfolio;
   package Graphs renames G.Algorithms;
   package Jobs renames G.Scheduling;
   use type Graphs.Keys.Set;
   use type Graphs.Groups.Vector;
   use type G.Graph;
   function S (V : Unbounded_String) return String renames To_String;
   function U (V : String) return Unbounded_String renames To_Unbounded_String;
   procedure Write (Path, Data : String) renames Project_Tools.Files.Write_Raw_File;
   Root : constant String := T.Fresh_Temp_Dir ("dependency-cycle");
   LF : constant Character := ASCII.LF;
   Paths, Identities : Texts;
   Registry : A.Store;
   DB : C.Store;
   Status : R.Operation_Result;
   First, Next : G.Graph;
   Alpha, Beta, Client : Quality_Manager.Identities.Project_Key;

   procedure Pin (Name, Target : String; Location : String := "") is
      Actual : constant String := (if Location = "" then Target else Location);
   begin
      Write (Root & "/" & Name & "/alire/alire.lock",
             "[solution]" & LF & "[solution.context]" & LF & "solved = true" & LF
             & "[[solution.state]]" & LF & "crate = """ & Target & """" & LF
             & "transitivity = ""direct""" & LF & "versions = ""*""" & LF & "fulfilment = ""linked""" & LF
             & "[solution.state.link]" & LF & "path = ""../" & Actual & """" & LF);
   end Pin;

   procedure Register (Name, Target : String; Key : out Quality_Manager.Identities.Project_Key) is
      Path : constant String := Root & "/" & Name;
   begin
      Ada.Directories.Create_Path (Path & "/alire");
      Write (Path & "/alire.toml", "name = """ & Name & """" & LF & "version = ""1.0.0""" & LF
             & "[[depends-on]]" & LF & Target & " = ""*""" & LF & "[[pins]]" & LF
             & Target & " = { path = ""../" & Target & """ }" & LF);
      Pin (Name, Target);
      Key := (Identities (Assessment), Ada_Quality.Storage.Registry.Add_Project (Registry, Path), U (Path));
   end Register;

   function Capture (Generation : Positive) return G.Graph is
     (G.Capture (DB, Generation, S (Paths (Assessment)), S (Identities (Assessment))));

   function Key (Project : Quality_Manager.Identities.Project_Key) return String is
   begin
      for Node of First.Nodes loop
         if Quality_Manager.Identities.Equal (Project, Node.Project) then return Graphs.Key (Node); end if;
      end loop;
      raise Program_Error with "missing registered project";
   end Key;

   procedure Refuse (Location : String) is
      Row : C.Stored_Entity;
   begin
      Pin ("client", "alpha", Location);
      begin
         Next := Capture (2);
         Assert (False, "unresolved or substituted pin accepted");
      exception
         when G.Unavailable => null;
      end;
      C.Read (DB, "portfolio-graph:2", Row, Status);
      Assert (Status.Kind = R.Not_Found and then G.Read (DB, 1, S (Identities (Assessment))) = First,
              "failed capture modified history");
   end Refuse;
begin
   Create (Root, Paths, Identities);
   A.Open (Registry, S (Paths (Assessment)));
   Register ("alpha", "beta", Alpha);
   Register ("beta", "alpha", Beta);
   Register ("client", "alpha", Client);
   A.Close (Registry);
   C.Open (DB, S (Paths (Coordinator)), True, Status);
   Assert (Status.Kind = R.Success, "open graph store");
   First := Capture (1);
   Assert (Graphs.Components (Graphs.Analyze (First)) = [[Key (Alpha), Key (Beta)], [Key (Client)]],
           "wrong dependency-first component order");
   Assert (G.Downstream.Mandatory (First, Beta) = [Key (Alpha), Key (Client)]
           and then Jobs.Resources (First, Alpha) =
             [Jobs.Resource (Alpha), Jobs.Resource (Beta), Jobs.Resource (Client)], "incomplete cyclic impact");
   Refuse ("absent");
   Refuse ("beta");
   Pin ("client", "alpha");
   C.Close (DB, Status);
   C.Open (DB, S (Paths (Coordinator)), True, Status, Require_Existing => True);
   Assert (Status.Kind = R.Success and then Capture (1) = First, "restart changed cyclic graph");
   Write (Root & "/beta/beta.ads", "package Beta is end Beta;" & LF);
   Next := Capture (2);
   Assert (Graphs.Compare (Graphs.Analyze (First), Graphs.Analyze (Next)).Affected =
             [Key (Alpha), Key (Beta), Key (Client)], "cycle did not propagate mutable pin change");
   Assert (G.Read (DB, 1, S (Identities (Assessment))) = First, "prior generation changed");
   C.Close (DB, Status);
   Ada.Directories.Delete_Tree (Root);
end Check_Orchestration;
