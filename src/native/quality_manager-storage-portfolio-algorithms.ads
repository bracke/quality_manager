with Quality_Manager.Qualification;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Containers.Indefinite_Ordered_Sets;

--  Bounded, deterministic analysis of one historical portfolio generation.
package Quality_Manager.Storage.Portfolio.Algorithms is
   package Keys is new Ada.Containers.Indefinite_Ordered_Sets (String);
   package Groups is new Ada.Containers.Vectors (Positive, Keys.Set, Keys."=");
   type Analysis is private;
   type Changes is record
      Added, Removed, Changed, Affected : Keys.Set;
   end record;
   --  Changed compares local evidence. Affected also includes changed closures.

   function Key (Node : Vertex) return String;
   --  Stable identity for a registered manifest in one project and scope.
   function Target (Value : Analysis; Edge : AQ.Dependency) return String;
   --  Exact resolved endpoint, including external dependencies.
   function Analyze (Value : Graph; Maximum_Nodes : Positive := 512;
                     Maximum_Edges : Positive := 8192; Maximum_Steps : Positive := 8_000_000) return Analysis;
   --  Refuse incomplete, inconsistent or excessive evidence with Unavailable.
   function Lookup (Value : Analysis; Id : String; Transitive, Downstream : Boolean) return Keys.Set;
   --  Downstream reverses the relation. Closures exclude the starting node.
   function Components (Value : Analysis) return Groups.Vector;
   --  Strongly connected components in dependency-first topological order.
   function Fingerprint (Value : Analysis; Id : String) return String;
   --  SHA-256 over sorted reachable evidence, including the root.
   function Compare (Before, After : Analysis) return Changes;
   --  Both generations must belong to the same coordinator and assessment registry.
   package Invalidation is
      type Receipt is private;
      function Bind
        (Item : in out Store; Generation : Positive; Assessment, Consumer : String;
         Evidence : Qualification.Witness) return Receipt;
      --  Retain with independent Impact evidence at observation time. Refuse stale inputs.
      procedure Revalidate
        (Item : in out Store; Latest : Positive; Assessment, Consumer : String;
         Original : Receipt; Evidence : in out Qualification.Witness);
      --  Clear a passing witness if its binding, history or reachable live inputs cannot be verified.
      --  Never grants a pass. Requalify after 64 generations.
   private
      type Receipt is record
         First : Natural := 0;
         Owner, Registry, Root, Closure, Witness : Text;
      end record;
   end Invalidation;
private
   package Relations is new Ada.Containers.Indefinite_Ordered_Maps (String, Keys.Set, "=" => Keys."=");
   package Digests is new Ada.Containers.Indefinite_Ordered_Maps (String, String);
   type Analysis is record
      Coordinator, Assessment : Text;
      Direct, Reach : Relations.Map;
      Evidence, Hashes, Targets : Digests.Map;
      Order : Groups.Vector;
   end record;
end Quality_Manager.Storage.Portfolio.Algorithms;
