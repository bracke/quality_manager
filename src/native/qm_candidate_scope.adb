with Ada.Containers.Indefinite_Ordered_Sets;
with Improve.Storage;
with Quality_Manager.Identities;
with Quality_Manager.Results;

package body QM_Candidate_Scope is
   use Ada.Strings.Unbounded;
   use type Quality_Manager.Results.Result_Kind;
   use type Quality_Manager.Protection.File_Entry;
   package P renames Quality_Manager.Protection;
   package I renames Quality_Manager.Identities;
   package Paths is new Ada.Containers.Indefinite_Ordered_Sets (String);

   function Read_Plan
     (State_Path, Plan_Id : String; Revision : Positive; Expected_Content : String)
      return Improve.Model.Plan_Revision is
      Store : Improve.Storage.Store;
   begin
      Improve.Storage.Open (Store, State_Path, Writable => False);
      declare
         Value : constant Improve.Model.Plan_Revision := Improve.Storage.Load (Store, Plan_Id, Revision);
      begin
         Improve.Storage.Close (Store);
         if Improve.Model.Plan_Content_Fingerprint (Value) /= Expected_Content then
            raise Inspection_Error with "scope plan content differs from immutable coordinator work";
         end if;
         return Value;
      end;
   exception
      when Improve.Argument_Error =>
         Improve.Storage.Close (Store);
         raise Inspection_Error with "scope plan revision is absent from the owner store";
   end Read_Plan;

   function Task_Of (Plan : Improve.Model.Plan_Revision; Id : String) return Improve.Model.Task_Specification is
   begin
      for Value of Plan.Tasks loop
         if To_String (Value.Id) = Id then return Value; end if;
      end loop;
      raise Inspection_Error with "scope task is absent from the exact stored revision";
   end Task_Of;

   procedure Check_Inventories (Original, Proposed : P.Inventory) is
   begin
      if Original.Version /= 2 or else Proposed.Version /= 2
        or else P.Validate (Original).Kind /= Quality_Manager.Results.Success
        or else P.Validate (Proposed).Kind /= Quality_Manager.Results.Success
      then
         raise Inspection_Error with "scope requires supported complete inventories with exact executable masks";
      end if;
   end Check_Inventories;

   function Inspect
     (State_Path, Plan_Id : String; Revision : Positive; Expected_Content, Task_Id : String;
      Original, Proposed : P.Inventory) return Report is
      Plan : constant Improve.Model.Plan_Revision := Read_Plan (State_Path, Plan_Id, Revision, Expected_Content);
      Subject : constant Improve.Model.Task_Specification := Task_Of (Plan, Task_Id);
      Allowed : Paths.Set;
      Result : Report;
      Before, After : Positive := 1;

      procedure Changed (Path : Unbounded_String) is
      begin
         Result.Changes := Result.Changes + 1;
         if not Allowed.Contains (To_String (Path)) then Result.Rejected.Append (Path); end if;
      end Changed;

      procedure Compare is
      begin
         while Before <= Original.Files.Last_Index or else After <= Proposed.Files.Last_Index loop
            if Before > Original.Files.Last_Index then
               Changed (Proposed.Files (After).Path);
               After := After + 1;
            elsif After > Proposed.Files.Last_Index then
               Changed (Original.Files (Before).Path);
               Before := Before + 1;
            elsif Original.Files (Before).Path < Proposed.Files (After).Path then
               Changed (Original.Files (Before).Path);
               Before := Before + 1;
            elsif Proposed.Files (After).Path < Original.Files (Before).Path then
               Changed (Proposed.Files (After).Path);
               After := After + 1;
            else
               if Original.Files (Before) /= Proposed.Files (After) then Changed (Original.Files (Before).Path); end if;
               Before := Before + 1;
               After := After + 1;
            end if;
         end loop;
      end Compare;
   begin
      Check_Inventories (Original, Proposed);
      for Path of Subject.Relevant_Files loop Allowed.Include (To_String (Path)); end loop;
      Compare;
      Result.Task_Contract := To_Unbounded_String
        (Improve.Model.Effective_Task_Contract_Fingerprint (Plan, Subject.Id));
      Result.Present := True;
      Result.Digest := To_Unbounded_String (I.Canonical_Digest
        ([I.Text_Value ("qm-candidate-scope-v1"), I.Text_Value (Expected_Content), I.Text_Value (Task_Id),
          I.Text_Value (To_String (Result.Task_Contract)), I.Text_Value (P.Inventory_Digest (Original)),
          I.Text_Value (P.Inventory_Digest (Proposed)), I.Text_Value (Result.Changes'Image)]));
      for Path of Result.Rejected loop
         Result.Digest := To_Unbounded_String (I.Canonical_Digest
           ([I.Text_Value (To_String (Result.Digest)), I.Text_Value (To_String (Path))]));
      end loop;
      return Result;
   end Inspect;

   procedure Require_Present (Value : Report) is
   begin
      if not Value.Present then raise Inspection_Error with "scope report is absent"; end if;
   end Require_Present;

   function Accepted (Value : Report) return Boolean is
   begin
      Require_Present (Value);
      return Value.Rejected.Is_Empty;
   end Accepted;

   function Changed_Files (Value : Report) return Natural is
   begin
      Require_Present (Value);
      return Value.Changes;
   end Changed_Files;

   function Rejected_Paths (Value : Report) return Improve.Model.UString_Vectors.Vector is
   begin
      Require_Present (Value);
      return Value.Rejected;
   end Rejected_Paths;

   function Contract (Value : Report) return String is
   begin
      Require_Present (Value);
      return To_String (Value.Task_Contract);
   end Contract;

   function Identity (Value : Report) return String is
   begin
      Require_Present (Value);
      return To_String (Value.Digest);
   end Identity;
end QM_Candidate_Scope;
