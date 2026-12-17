with Ada_Quality.Candidate_Sources;
private with Ada_Quality.Workspaces;

--  Replace a resolved local pin only inside a private Ada Quality workspace.
package Quality_Manager.Storage.Portfolio.Overlays is
   type Workspace is limited private;
   procedure Prepare
     (Item : in out Workspace; Consumer : AQ.Inventory; Crate, Expected_Source, Expected_Candidate : String;
      Subject : Ada_Quality.Candidate_Sources.View);
   --  Require a current consumer, an exact sibling resolution and an immutable native subject.
   --  Refuse unsupported layouts and changed dependency manifests. Never edit registered trees.
   function Path (Item : Workspace) return String;
   --  Private staged consumer root, empty after cleanup or failed preparation.
   procedure Verify (Item : Workspace);
   --  Recheck registered inputs, native evidence and staged resolution before use.
   procedure Cleanup (Item : in out Workspace);
   --  Discard the private tree. Finalization also releases its temporary directory.
private
   type Workspace is limited record
      Stage : Ada_Quality.Workspaces.Workspace;
      Original, Staged : AQ.Inventory;
      Candidate : Ada_Quality.Candidate_Sources.View;
      Target : Text;
   end record;
end Quality_Manager.Storage.Portfolio.Overlays;
