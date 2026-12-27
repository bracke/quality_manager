with Quality_Manager.Storage.Schema;
with Quality_Manager.Compiler_Diagnostics;

package Quality_Manager.Storage.Corrections is
   type Reason is (Missed_Target, Introduced_Regression, Compilation, Audit_Output);
   --  Closed feedback vocabulary. No candidate text becomes instructions.

   function Pending (Fence : Candidate_Fence) return Boolean;
   --  True only for a durable correction intent. Resume checks the subject and live lease again.

   function Renewable (Fence : Candidate_Fence) return Boolean;
   --  Only exhausted target, regression and compiler receipts may enter a new batch.

   procedure Renew
     (Item : in out Store; Work_Id : String; Completed : Positive;
      Result : out Quality_Manager.Results.Operation_Result);
   --  After fresh delegation, restore the exact rejection at the signed attempt boundary.

   procedure Reject
     (Item : in out Store; Value : Quality_Manager.Candidates.Evidence;
      Gates : Quality_Manager.Qualification.Witness_Set;
      Maximum_Attempts : Positive; Result : out Quality_Manager.Results.Operation_Result);
   --  Validate owner witnesses and retain the rejection before any external action.
   --  Inconclusive, stale and out-of-scope work cannot request another execution.

   procedure Reject_Compilation
     (Item : in out Store; Value : Quality_Manager.Candidates.Evidence;
      Report : Compiler_Diagnostics.Report; Maximum_Attempts : Positive;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Retain independent compiler evidence before retiring an uncompilable export.
   function Compilation_Detail (Fence : Candidate_Fence; Value : Quality_Manager.Candidates.Evidence) return String;
   --  Read the exact compiler receipt after a restart or signed renewal.

   procedure Reject_Output
     (Item : in out Store; Value : Quality_Manager.Candidates.Evidence;
      Maximum_Attempts : Positive; Result : out Quality_Manager.Results.Operation_Result);
   --  For the exact programme audit only, before building a mismatched documentary export.

   procedure Resume
     (Item : in out Store; Work_Id : String; Maximum_Attempts : Positive;
      Reset : not null access procedure
        (Work : Schema.Work_Item; Value : Quality_Manager.Candidates.Evidence;
         Why : Reason; Identity : String; Result : out Quality_Manager.Results.Operation_Result);
      Result : out Quality_Manager.Results.Operation_Result);
   --  Reconcile the original native generation, then retire its evidence and requeue the same dispatch.
   --  The native owner must adopt exact committed replay and refuse any other generation.
end Quality_Manager.Storage.Corrections;
