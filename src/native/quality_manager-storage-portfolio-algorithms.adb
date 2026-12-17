with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.SHA256;
with Quality_Manager.Frames;

package body Quality_Manager.Storage.Portfolio.Algorithms is
   use type AQ.Scope;
   function S (V : Text) return String renames To_String;
   procedure Check (OK : Boolean) is
   begin
      if not OK then raise Unavailable with "inconsistent or excessive dependency graph"; end if;
   end Check;

   function Hex (V : String; Size : Positive := 64) return Boolean is
     (V'Length = Size and then (for all C of V => C in 'a' .. 'f' | '0' .. '9'));

   function Valid (V : Text; Archive : Boolean := False) return Boolean is
     ((Length (V) = 71 and then Slice (V, 1, 7) = "sha256:" and then Hex (Slice (V, 8, 71)))
      or else (Archive and then Length (V) = 135 and then Slice (V, 1, 7) = "sha512:"
               and then Hex (Slice (V, 8, 135), 128)));

   procedure Put (Data : in out Text; Field : String) is
   begin
      Check (Field'Length in 1 .. 16_384);
      Frames.Put (Data, Field);
   end Put;

   function Key (Node : Vertex) return String is
      Data : Text;
   begin
      Put (Data, "registered-v1");
      Put (Data, S (Node.Project.Quality_Database_Id));
      Put (Data, Node.Project.Quality_Project_Id'Image);
      Put (Data, S (Node.Project.Canonical_Path));
      Put (Data, S (Node.Source.Root));
      Put (Data, Node.Source.Context'Image);
      return GNAT.SHA256.Digest (S (Data));
   end Key;

   function Resolution (Edge : AQ.Dependency) return String is
      Data : Text;
   begin
      Check (Valid (Edge.Source_Identity, not Mutable (Edge)));
      Put (Data, "resolution-v1");
      Put (Data, S (Edge.Crate));
      Put (Data, S (Edge.Version));
      Put (Data, Edge.Origin'Image);
      Put (Data, S (Edge.Location));
      Put (Data, S (Edge.Source_Identity));
      if Edge.Origin = AQ.Git_Checkout then
         Check (Hex (S (Edge.Commit), 40) or else Hex (S (Edge.Commit)));
         Put (Data, S (Edge.Repository));
         Put (Data, S (Edge.Commit));
      else
         Check (Length (Edge.Repository) = 0 and then Length (Edge.Commit) = 0);
      end if;
      return GNAT.SHA256.Digest (S (Data));
   end Resolution;

   function Target (Value : Analysis; Edge : AQ.Dependency) return String is
      Id : constant String := Resolution (Edge);
   begin
      Check (Value.Targets.Contains (Id));
      return Value.Targets.Element (Id);
   end Target;

   function Analyze (Value : Graph; Maximum_Nodes : Positive := 512;
                     Maximum_Edges : Positive := 8192; Maximum_Steps : Positive := 8_000_000) return Analysis is
      Result : Analysis;
      Roots, Sources, Projects : Digests.Map;
      All_Keys : Keys.Set;
      Adjacent : Relations.Map;
      Steps, Edges, Bytes : Natural := 0;
      procedure Step is
      begin
         Steps := Steps + 1;
         Check (Steps <= Natural'Min (Maximum_Steps, 8_000_000));
      end Step;
      procedure Add (Id : String) is
      begin
         if All_Keys.Contains (Id) then return; end if;
         All_Keys.Insert (Id);
         Check (Natural (All_Keys.Length) <= Positive'Min (Maximum_Nodes, 512));
         Adjacent.Insert (Id, Keys.Empty_Set);
         Result.Direct.Insert (Id, Keys.Empty_Set);
      end Add;
      procedure Connect (Node : Vertex) is
         Id : constant String := Key (Node);
         Data : Text;
         Names, Rows : Keys.Set;
      begin
         Put (Data, Id);
         Put (Data, S (Node.Source.Crate));
         Put (Data, S (Node.Source.Source_Identity));
         Put (Data, S (Node.Source.Manifest_SHA256));
         Put (Data, S (Node.Source.Lock_SHA256));
         for Edge of Node.Source.Dependencies loop
            Step;
            Edges := Edges + 1;
            Check (Edges <= Natural'Min (Maximum_Edges, 8192) and then not Names.Contains (S (Edge.Crate)));
            Names.Insert (S (Edge.Crate));
            declare
               Token : constant String := Resolution (Edge);
               Local : constant Boolean := Mutable (Edge) and then Roots.Contains (S (Edge.Location));
               Dest : constant String := (if Local then Roots.Element (S (Edge.Location)) else Token);
               Row : Text;
            begin
               if Mutable (Edge) then
                  Check (Element (Edge.Location, 1) = '/');
                  declare
                     Binding : constant String := S (Edge.Source_Identity) & S (Edge.Crate);
                  begin
                     Check (not Sources.Contains (S (Edge.Location))
                            or else Sources.Element (S (Edge.Location)) = Binding);
                     Sources.Include (S (Edge.Location), Binding);
                  end;
               end if;
               if not Local then
                  Add (Dest);
                  Result.Evidence.Include (Dest, Token);
               end if;
               Result.Targets.Include (Token, Dest);
               Adjacent (Id).Include (Dest);
               if Edge.Direct then Result.Direct (Id).Include (Dest); end if;
               Put (Row, Token);
               Put (Row, Dest);
               Put (Row, S (Edge.Constraint_Text));
               Put (Row, Edge.Kind'Image);
               Put (Row, Edge.Direct'Image);
               Rows.Insert (GNAT.SHA256.Digest (S (Row)));
               Bytes := Bytes + Length (Row) + Length (Edge.Location) + Length (Edge.Repository)
                 + Length (Edge.Crate) + Length (Edge.Version);
               Check (Bytes <= 2_097_152);
            end;
         end loop;
         for Row of Rows loop Put (Data, Row); end loop;
         Result.Evidence.Insert (Id, GNAT.SHA256.Digest (S (Data)));
      end Connect;

      procedure Explore (Id : String) is
         Seen, Pending : Keys.Set;
         Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
      begin
         Seen.Insert (Id);
         Pending.Insert (Id);
         while not Pending.Is_Empty loop
            declare
               Next : constant String := Pending.First_Element;
            begin
               Pending.Delete_First;
               for Dest of Adjacent (Next) loop
                  Step;
                  if not Seen.Contains (Dest) then
                     Pending.Insert (Dest);
                     Seen.Insert (Dest);
                  end if;
               end loop;
            end;
         end loop;
         GNAT.SHA256.Update (Hash, "portfolio-closure-v1" & Id);
         for Dest of Seen loop
            GNAT.SHA256.Update (Hash, Dest & Result.Evidence.Element (Dest));
         end loop;
         Result.Hashes.Insert (Id, GNAT.SHA256.Digest (Hash));
         Seen.Delete (Id);
         Result.Reach.Insert (Id, Seen);
      end Explore;

      procedure Order_Components is
         Assigned : Keys.Set;
      begin
         for Id of All_Keys loop
            if not Assigned.Contains (Id) then
               declare
                  Group : Keys.Set;
               begin
                  Group.Insert (Id);
                  for Dest of Result.Reach (Id) loop
                     Step;
                     if Result.Reach (Dest).Contains (Id) then Group.Insert (Dest); end if;
                  end loop;
                  Assigned.Union (Group);
                  --  A strict dependency reaches fewer vertices than its consumer.
                  --  Ties retain the stable lexical order of component representatives.
                  declare
                     Position : Positive := 1;
                     Size : constant Natural := Natural (Result.Reach (Id).Length);
                  begin
                     for Earlier of Result.Order loop
                        Step;
                        exit when Natural (Result.Reach (Earlier.First_Element).Length) > Size;
                        Position := Position + 1;
                     end loop;
                     Result.Order.Insert (Position, Group);
                  end;
               end;
            end if;
         end loop;
      end Order_Components;
   begin
      Check (Value.Nodes.Last_Index in 1 .. 256 and then Length (Value.Coordinator) > 0
             and then Length (Value.Assessment) > 0 and then Length (Value.Snapshot) > 0);
      Result.Coordinator := Value.Coordinator;
      Result.Assessment := Value.Assessment;
      for Node of Value.Nodes loop
         declare
            Id : constant String := Key (Node);
            Path : constant String := S (Node.Source.Root);
            Binding : constant String := S (Node.Source.Source_Identity) & S (Node.Source.Crate);
         begin
            Check (Node.Project.Quality_Database_Id = Value.Assessment and then Path (Path'First) = '/'
                   and then Valid (Node.Source.Source_Identity) and then Hex (S (Node.Source.Manifest_SHA256))
                   and then Hex (S (Node.Source.Lock_SHA256)) and then not All_Keys.Contains (Id));
            if Node.Source.Context = AQ.Production then
               Check (Node.Project.Canonical_Path = Path and then not Roots.Contains (Path));
               Check (not Projects.Contains (Node.Project.Quality_Project_Id'Image));
               Projects.Insert (Node.Project.Quality_Project_Id'Image, Path);
               Roots.Insert (Path, Id);
            end if;
            Check (not Sources.Contains (Path) or else Sources.Element (Path) = Binding);
            Sources.Include (Path, Binding);
            Add (Id);
         end;
      end loop;
      for Node of Value.Nodes loop
         declare
            Project : constant String := S (Node.Project.Canonical_Path);
            Root : constant String := S (Node.Source.Root);
            Id : constant String := Node.Project.Quality_Project_Id'Image;
         begin
            Check (Projects.Contains (Id) and then Projects.Element (Id) = Project);
            if Node.Source.Context /= AQ.Production then
               Check (Root'Length > Project'Length + 1 and then Root (1 .. Project'Length + 1) = Project & "/");
            end if;
            Connect (Node);
         end;
      end loop;
      for Id of All_Keys loop Explore (Id); end loop;
      Order_Components;
      return Result;
   end Analyze;

   function Lookup (Value : Analysis; Id : String; Transitive, Downstream : Boolean) return Keys.Set is
      Links : Relations.Map renames Value.Direct;
      Result : Keys.Set;
   begin
      Check (Links.Contains (Id));
      if not Downstream then
         return (if Transitive then Value.Reach.Element (Id) else Links.Element (Id));
      end if;
      for Cursor in Links.Iterate loop
         declare
            Root : constant String := Relations.Key (Cursor);
         begin
            if (if Transitive then Value.Reach (Root).Contains (Id) else Links (Root).Contains (Id)) then
               Result.Insert (Root);
            end if;
         end;
      end loop;
      return Result;
   end Lookup;

   function Components (Value : Analysis) return Groups.Vector is (Value.Order);

   function Fingerprint (Value : Analysis; Id : String) return String is
   begin
      Check (Value.Hashes.Contains (Id));
      return Value.Hashes.Element (Id);
   end Fingerprint;

   function Compare (Before, After : Analysis) return Changes is
      Result : Changes;
   begin
      Check (Before.Coordinator = After.Coordinator and then Before.Assessment = After.Assessment
             and then not Before.Evidence.Is_Empty and then not After.Evidence.Is_Empty);
      for Cursor in Before.Evidence.Iterate loop
         declare
            Id : constant String := Digests.Key (Cursor);
         begin
            if not After.Evidence.Contains (Id) then
               Result.Removed.Insert (Id);
            else
               if Before.Evidence.Element (Id) /= After.Evidence.Element (Id) then Result.Changed.Insert (Id); end if;
               if Fingerprint (Before, Id) /= Fingerprint (After, Id) then Result.Affected.Insert (Id); end if;
            end if;
         end;
      end loop;
      for Cursor in After.Evidence.Iterate loop
         if not Before.Evidence.Contains (Digests.Key (Cursor)) then Result.Added.Insert (Digests.Key (Cursor)); end if;
      end loop;
      return Result;
   end Compare;
   package body Invalidation is separate;
end Quality_Manager.Storage.Portfolio.Algorithms;
