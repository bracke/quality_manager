with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Strings.Fixed;
with Ada_Quality.Reporting.Snapshots;
with Quality_Manager.Frames;

package body Quality_Manager.Storage.Portfolio is
   package R renames Ada_Quality.Reporting;
   package S renames R.Snapshots;
   use type Results.Result_Kind;
   use type AQ.Scope;
   --  The upstream source reader opens evidence with exclusive Ada stream
   --  handles. Serialize in-process captures before the first owner read.
   Capture_Gate : GNAT.Semaphores.Binary_Semaphore (True, GNAT.Semaphores.Default_Ceiling);
   type Capture_Lock is new Ada.Finalization.Limited_Controlled with null record;
   overriding procedure Initialize (Lock : in out Capture_Lock);
   overriding procedure Finalize (Lock : in out Capture_Lock);
   overriding procedure Initialize (Lock : in out Capture_Lock) is
   begin
      Capture_Gate.Seize;
   end Initialize;
   overriding procedure Finalize (Lock : in out Capture_Lock) is
   begin
      Capture_Gate.Release;
   end Finalize;

   Magic : constant String := "portfolio-graph-v1";
   function U (Value : String) return Text renames To_Unbounded_String;

   procedure Require (Test : Boolean) is
   begin
      if not Test then raise Unavailable with "inconsistent portfolio evidence"; end if;
   end Require;

   function Encode (Value : Graph) return Text is
      Buffer : Text;
      procedure Put (Field : String) is
      begin
         Frames.Put (Buffer, Field);
         Require (Length (Buffer) <= 1_048_576);
      end Put;
      procedure Put (Field : Text) is
      begin
         Put (To_String (Field));
      end Put;
   begin
      Put (Magic);
      Put (AQ.Contract);
      Put (Value.Generation'Image);
      Put (Value.Coordinator);
      Put (Value.Assessment);
      Put (Value.Snapshot);
      Put (Value.Nodes.Last_Index'Image);
      for Node of Value.Nodes loop
         declare
            Source : AQ.Inventory renames Node.Source;
         begin
            Put (Node.Project.Quality_Project_Id'Image);
            Put (Node.Project.Canonical_Path);
            Put (Source.Root);
            Put (Source.Crate);
            Put (Source.Source_Identity);
            Put (Source.Manifest_SHA256);
            Put (Source.Lock_SHA256);
            Put (Source.Context'Image);
            Put (Source.Dependencies.Last_Index'Image);
            for Edge of Source.Dependencies loop
               Put (Edge.Crate);
               Put (Edge.Constraint_Text);
               Put (Edge.Version);
               Put (Edge.Kind'Image);
               Put (Edge.Direct'Image);
               Put (Edge.Origin'Image);
               Put (Edge.Location);
               Put (Edge.Source_Identity);
               Put (Edge.Repository);
               Put (Edge.Commit);
            end loop;
         end;
      end loop;
      return Buffer;
   end Encode;

   function Decode (Bytes : String) return Graph is
      Cursor : Positive := Bytes'First;
      function Take return String is (Frames.Take (Bytes, Cursor));
      Value : Graph;
      Count : Positive;
   begin
      Require (Take = Magic and then Take = AQ.Contract);
      Value.Generation := Positive'Value (Take);
      Value.Coordinator := U (Take);
      Value.Assessment := U (Take);
      Value.Snapshot := U (Take);
      Count := Positive'Value (Take);
      Require (Count <= 256);
      for J in 1 .. Count loop
         declare
            Node : Vertex;
            Source : AQ.Inventory renames Node.Source;
            Edges : Natural;
         begin
            Node.Project.Quality_Database_Id := Value.Assessment;
            Node.Project.Quality_Project_Id := Positive'Value (Take);
            Node.Project.Canonical_Path := U (Take);
            Source.Root := U (Take);
            Source.Crate := U (Take);
            Source.Source_Identity := U (Take);
            Source.Manifest_SHA256 := U (Take);
            Source.Lock_SHA256 := U (Take);
            Source.Context := AQ.Scope'Value (Take);
            Edges := Natural'Value (Take);
            for K in 1 .. Edges loop
               declare
                  Edge : AQ.Dependency;
               begin
                  Edge.Crate := U (Take);
                  Edge.Constraint_Text := U (Take);
                  Edge.Version := U (Take);
                  Edge.Kind := AQ.Scope'Value (Take);
                  Edge.Direct := Boolean'Value (Take);
                  Edge.Origin := AQ.Resolution'Value (Take);
                  Edge.Location := U (Take);
                  Edge.Source_Identity := U (Take);
                  Edge.Repository := U (Take);
                  Edge.Commit := U (Take);
                  Source.Dependencies.Append (Edge);
               end;
            end loop;
            Value.Nodes.Append (Node);
         end;
      end loop;
      Require (Cursor > Bytes'Last and then Encode (Value) = Bytes);
      return Value;
   exception
      when Frames.Invalid | Constraint_Error => raise Unavailable;
   end Decode;

   function Read (Item : in out Store; Generation : Positive; Expected_Id : String) return Graph is
      Data : Text;
      Status : Results.Operation_Result;
   begin
      Graph_Generation (Item, Generation, False, Data, Status);
      Require (Status.Kind = Results.Success);
      return Value : constant Graph := Decode (To_String (Data)) do
         Require (Value.Generation = Generation and then Value.Coordinator = Identity (Item)
                  and then Value.Assessment = Expected_Id);
      end return;
   end Read;

   function Capture
     (Item : in out Store; Generation : Positive; Database_Path, Expected_Id : String;
      Extra : Contexts := []) return Graph is
      Lock : Capture_Lock;
      pragma Unreferenced (Lock);
      Guard : constant S.Guard := S.Hold (Database_Path, Expected_Id);
      Session : R.Session;
      Value : Graph;
      Data : Text;
      Status : Results.Operation_Result;
      Used : Natural := 0;
      procedure Add (Row : R.Project_Record; Root : Text; Kind : AQ.Scope) is
         Node : Vertex;
      begin
         Require (Value.Nodes.Last_Index < 256 and then (for all Prior of Value.Nodes =>
                    Prior.Source.Root /= Root or else Prior.Source.Context /= Kind));
         Node.Project := (U (Expected_Id), Row.Id, Row.Path);
         Node.Source := AQ.Inspect (To_String (Root), Kind);
         Require (Node.Source.Root = Root and then Length (Node.Source.Source_Identity) > 0);
         Value.Nodes.Append (Node);
      end Add;
   begin
      R.Open (Session, Database_Path);
      Require (S.Ready (Guard) and then R.Database_Identity (Session) = Expected_Id
               and then R.Snapshot_Identity (Session) = S.Snapshot_Identity (Guard) and then Extra'Length <= 255);
      Value.Generation := Generation;
      Value.Coordinator := U (Identity (Item));
      Value.Assessment := U (Expected_Id);
      Value.Snapshot := U (R.Snapshot_Identity (Session));
      for Row of R.Projects (Session) loop
         Add (Row, Row.Path, AQ.Production);
         for Other of Extra loop
            if Other.Project = Row.Id then
               Require (Other.Kind /= AQ.Production and then
                        Ada.Strings.Fixed.Index (To_String (Other.Root), To_String (Row.Path) & "/") = 1);
               Add (Row, Other.Root, Other.Kind);
               Used := Used + 1;
            end if;
         end loop;
      end loop;
      R.Close (Session);
      Require (Used = Extra'Length and then not Value.Nodes.Is_Empty);
      Data := Encode (Value);
      for Node of Value.Nodes loop Require (AQ.Current (Node.Source)); end loop;
      Graph_Generation (Item, Generation, True, Data, Status);
      if Status.Kind /= Results.Success then raise Unavailable with Results.Message (Status); end if;
      return Value;
   exception
      when AQ.Unavailable => raise Unavailable with "unavailable dependency inventory";
   end Capture;
end Quality_Manager.Storage.Portfolio;
