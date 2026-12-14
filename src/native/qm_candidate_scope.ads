with Ada.Strings.Unbounded;
with Improve.Model;
with Quality_Manager.Protection;

--  Optional typed Improve adapter; complete inventories are supplied by the independent native owner adapter.
package QM_Candidate_Scope is
   --  Match every observed source change to one exact stored task without granting integration authority.
   Inspection_Error : exception;
   --  Missing, substituted, unsupported or absent source/task evidence.
   type Report is private;
   --  Owner-created positive or negative scope evidence, distinct from all other candidate obligations.

   function Inspect
     (State_Path, Plan_Id : String; Revision : Positive; Expected_Content, Task_Id : String;
      Original, Proposed : Quality_Manager.Protection.Inventory) return Report;
   --  Read the exact immutable plan through Improve and check every addition, removal, byte and mode change.
   --  Inventories must come from a trusted complete native capture; callers cannot infer completeness from hashes.
   --  @param State_Path Existing Improve state, opened read-only without migration or recovery.
   --  @param Plan_Id Exact stored plan identity.
   --  @param Revision Exact positive revision; there is no latest-revision fallback.
   --  @param Expected_Content Complete originating plan-content fingerprint retained in coordinator work.
   --  @param Task_Id Exact Improve task; Relevant_Files is its authorized project-relative file set.
   --  @param Original Complete original inventory from the independently authenticated source adapter.
   --  @param Proposed Complete candidate inventory from the same trusted adapter, with exact executable masks.
   --  @return Private report retaining all disallowed paths and complete inventory/contract bindings.
   --  @exception Inspection_Error Missing or substituted content, task or supported inventory evidence.
   --  @exception Improve.Data_Error Corrupt, unavailable or unsupported stored plan evidence.
   --  @exception Improve.Dependency_Error Owner state cannot be opened through the read-only API.

   function Accepted (Value : Report) return Boolean;
   --  Return whether every observed change is explicitly authorized by the exact stored task.
   --  @param Value Present scope report.
   --  @return True only for a complete in-scope comparison; no other gate follows from it.
   --  @exception Inspection_Error Report is absent.
   function Changed_Files (Value : Report) return Natural;
   --  Count changed paths, including additions, removals and executable-mask-only changes.
   --  @param Value Present scope report.
   --  @return Number of distinct changed paths.
   --  @exception Inspection_Error Report is absent.
   function Rejected_Paths (Value : Report) return Improve.Model.UString_Vectors.Vector;
   --  Return every changed path outside the stored task's exact authorized set.
   --  @param Value Present scope report.
   --  @return Complete sorted rejection list, empty only when all changes are in scope.
   --  @exception Inspection_Error Report is absent.
   function Contract (Value : Report) return String;
   --  Return the authenticated dependency-qualified Improve task contract.
   --  @param Value Present scope report.
   --  @return Exact opaque owner contract; no fingerprint algorithm is reinterpreted.
   --  @exception Inspection_Error Report is absent.
   function Identity (Value : Report) return String;
   --  Bind the complete stored plan/task, both entire inventories and the scope conclusion.
   --  @param Value Present scope report.
   --  @return Domain-separated length-framed SHA-256; a hash cannot construct a report.
   --  @exception Inspection_Error Report is absent.
private
   type Report is record
      Present : Boolean := False;
      Changes : Natural := 0;
      Rejected : Improve.Model.UString_Vectors.Vector;
      Task_Contract, Digest : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end QM_Candidate_Scope;
