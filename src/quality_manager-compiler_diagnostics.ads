with Ada.Strings.Unbounded;
with Quality_Manager.Candidates;

--  Evidence for a failed compiler check on the approved Ada unit.
package Quality_Manager.Compiler_Diagnostics is
   type Report is private;
   --  Only a successful reference build and an attributable GNAT error produce a rejection.
   function Inspect
     (Subject : Candidates.Evidence; Unit_Name : String; Reference_OK, Candidate_Completed : Boolean;
      Exit_Code : Integer; Output : String) return Report;
   --  Extract bounded locations and known diagnostic forms. Never copy free-form output.
   function Detail (Item : Report) return String;
   --  Empty for inconclusive or unrelated failures.
   function Receipt (Item : Report; Subject : Candidates.Evidence) return String;
   --  Empty for another subject. Bind the report to the exact candidate and execution.
   function Read (Data : String; Subject : Candidates.Evidence) return String;
   --  Validate the persisted receipt before returning feedback on replay.
private
   type Report is record
      Binding, Text : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end Quality_Manager.Compiler_Diagnostics;
