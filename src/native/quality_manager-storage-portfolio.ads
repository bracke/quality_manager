with Ada_Quality.Dependency_Inventory;

--  Persistent adjacency lists from one held assessment registry.
package Quality_Manager.Storage.Portfolio is
   package AQ renames Ada_Quality.Dependency_Inventory;
   use type AQ.Resolution;
   subtype Text is AQ.Text;
   type Vertex is record
      Project : Identities.Project_Key;
      Source : AQ.Inventory;
   end record;
   --  Source.Dependencies are scoped resolution edges. Indirect rows describe
   --  reachability from the consumer, never an inferred direct edge.
   package Vertices is new Ada.Containers.Vectors (Positive, Vertex);
   type Graph is record
      Generation : Positive;
      Coordinator, Assessment, Snapshot : Text;
      Nodes : Vertices.Vector;
   end record;
   type Context is record
      Project : Positive;
      Root : Text;
      Kind : AQ.Scope;
   end record;
   type Contexts is array (Positive range <>) of Context;
   Unavailable : exception;

   function Capture
     (Item : in out Store; Generation : Positive; Database_Path, Expected_Id : String;
      Extra : Contexts := []; Persist : Boolean := True) return Graph;
   --  Include every nonremoved registration and optional scoped subcrates.
   --  Persist => False inspects current owner inputs without writing a generation.
   --  Generation starts at one. Exact replay succeeds, gaps and conflicts fail.
   function Read (Item : in out Store; Generation : Positive; Expected_Id : String) return Graph;
   --  Load historical evidence without consulting mutable source trees.
   function Mutable (Edge : AQ.Dependency) return Boolean is (Edge.Origin /= AQ.Release_Archive);
   --  Detached Git checkouts still have mutable working trees.
private
   --  The upstream source reader opens evidence with exclusive Ada stream
   --  handles. Serialize in-process captures before the first owner read.
   Capture_Gate : GNAT.Semaphores.Binary_Semaphore (True, GNAT.Semaphores.Default_Ceiling);
   type Capture_Lock is new Ada.Finalization.Limited_Controlled with null record;
   overriding procedure Initialize (Lock : in out Capture_Lock);
   overriding procedure Finalize (Lock : in out Capture_Lock);
end Quality_Manager.Storage.Portfolio;
