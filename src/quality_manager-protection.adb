with Ada.Strings.Fixed;
with Ada.Calendar;
with Ada.Calendar.Conversions;
with Quality_Manager.Identities;
with Quality_Manager.Model;
with Quality_Manager.Storage.Decoding;

package body Quality_Manager.Protection is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Identities;
   use Quality_Manager.Policies;
   use Quality_Manager.Results;
   use type Ada.Containers.Count_Type;
   use type Interfaces.Unsigned_64;

   function Present (Value : Text) return Boolean is
      Image : constant String := To_String (Value);
   begin
      return Image'Length in 1 .. 1_024 and then
        (for all Byte of Image => Byte >= ' ' and then Byte /= ASCII.DEL)
        and then (for some Byte of Image => Byte /= ' ');
   end Present;

   function SHA256 (Value : Text) return Boolean is
      Image : constant String := To_String (Value);
   begin
      return Image'Length = 64 and then (for all Byte of Image => Byte in '0' .. '9' | 'a' .. 'f');
   end SHA256;

   function Plan_Digest (Value : Text) return Boolean is
      Image : constant String := To_String (Value);
      Prefix : constant String := "plan-content-sha256-v2:";
   begin
      return Image'Length = Prefix'Length + 64
        and then Image (Image'First .. Image'First + Prefix'Length - 1) = Prefix
        and then SHA256 (To_Unbounded_String (Image (Image'First + Prefix'Length .. Image'Last)));
   end Plan_Digest;

   function Effective_Policy (Global, Project : Policy_Set) return Policy_Set is
      Value : Policy_Set := Intersect (Initial_Maximum, Intersect (Global, Project));
      Digest : Text := To_Unbounded_String (Canonical_Digest
        ([Text_Value ("qm-protected-policy-v1"), Text_Value (To_String (Value.Digest))]));
   begin
      for Action in Action_Kind loop
         Digest := To_Unbounded_String (Canonical_Digest
           ([Text_Value (To_String (Digest)), Text_Value (Action'Image),
             Text_Value (Global.Permissions (Action)'Image), Text_Value (Project.Permissions (Action)'Image),
             Text_Value (Value.Permissions (Action)'Image)]));
      end loop;
      Value.Digest := Digest;
      return Value;
   end Effective_Policy;

   function Action_Name (Action : Action_Kind) return String is
     ("protected-resource-v1:" & Action'Image);

   function Inventory_Digest (Value : Inventory) return String is
      Digest : Text := To_Unbounded_String (Canonical_Digest
        ([Text_Value (if Value.Version = 2 then "qm-protected-inventory-v2" else "qm-protected-inventory-v1"),
          Number_Value (Interfaces.Unsigned_64 (Value.Version)),
          Text_Value (To_String (Value.Source_Identity)), Text_Value (To_String (Value.Manifest_Digest)),
          Number_Value (Interfaces.Unsigned_64 (Value.Files.Length))]));
   begin
      for File_Data of Value.Files loop
         Digest := To_Unbounded_String (Canonical_Digest
           ([Text_Value (To_String (Digest)), Text_Value (To_String (File_Data.Path)),
             Text_Value (To_String (File_Data.SHA256)), Number_Value (File_Data.Size),
             Text_Value (File_Data.Executable'Image), Text_Value (File_Data.Kind'Image)]));
         if Value.Version = 2 then
            Digest := To_Unbounded_String (Canonical_Digest
              ([Text_Value (To_String (Digest)), Number_Value (Interfaces.Unsigned_64 (File_Data.Executable_Bits))]));
         end if;
      end loop;
      return To_String (Digest);
   end Inventory_Digest;

   function Valid_Path (Path : String) return Boolean is
      First : Positive := Path'First;
   begin
      if Path'Length not in 1 .. 4_096 or else Path (Path'First) = '/' or else Path (Path'Last) = '/' then
         return False;
      end if;
      for Index in Path'Range loop
         if Path (Index) < ' ' or else Path (Index) >= ASCII.DEL or else Path (Index) in '\' | ':' then
            return False;
         elsif Path (Index) = '/' then
            if Index = First or else Path (First .. Index - 1) in "." | ".." | ".git" then return False; end if;
            First := Index + 1;
         end if;
      end loop;
      return Path (First .. Path'Last) not in "." | ".." | ".git";
   end Valid_Path;

   function Valid_Executable (File_Data : File_Entry; Version : Natural) return Boolean is
     (if Version = 1 then File_Data.Executable_Bits = 0 else
        (Interfaces.Unsigned_64 (File_Data.Executable_Bits) and not 8#111#) = 0
        and then File_Data.Executable = (File_Data.Executable_Bits /= 0));

   function Validate (Value : Inventory) return Operation_Result is
      Previous : Text;
   begin
      if Value.Version not in 1 .. 2 then
         return Make_Result (Incompatible_Contract, "unsupported protection inventory", "qm.protection.version");
      elsif Value.Files.Length > Maximum_Files then
         return Make_Result (Resource_Limit, "protection inventory exceeds bound", "qm.protection.limit");
      elsif Value.Files.Is_Empty or else not Present (Value.Source_Identity) or else not SHA256 (Value.Manifest_Digest)
      then
         return Make_Result (Not_Ready, "complete independent source inventory is missing", "qm.protection.inventory");
      end if;
      for File_Data of Value.Files loop
         if File_Data.Kind /= Regular_File then
            return Make_Result (Incompatible_Contract, "unsupported inventory file kind", "qm.protection.file-kind");
         elsif not Valid_Executable (File_Data, Value.Version) then
            return Make_Result
              (Integrity_Error, "inventory executable bits are inconsistent", "qm.protection.executable-bits");
         elsif not Valid_Path (To_String (File_Data.Path)) or else not SHA256 (File_Data.SHA256)
           or else (Length (Previous) > 0 and then To_String (Previous) >= To_String (File_Data.Path))
         then
            return Make_Result (Integrity_Error, "inventory is not canonical and complete", "qm.protection.paths");
         end if;
         Previous := File_Data.Path;
      end loop;
      return Make_Result (Success);
   end Validate;

   function Contains (Path, Fragment : String) return Boolean is (Ada.Strings.Fixed.Index (Path, Fragment) > 0);
   function Ends_With (Path, Suffix : String) return Boolean is
     (Path'Length >= Suffix'Length and then Path (Path'Last - Suffix'Length + 1 .. Path'Last) = Suffix);

   function Build_Resources (Path : String) return Action_Set is
      Padded : constant String := '/' & Path & '/';
      Value : Action_Set := [others => False];
   begin
      Value (Modify_Coverage_Controls) := Contains (Path, "coverage") or else Contains (Path, "gcov")
        or else Ends_With (Path, ".gpr") or else Contains (Padded, "/config/");
      Value (Modify_Quality_Policy) := Contains (Path, "polic") or else Contains (Padded, "/config/");
      Value (Modify_Release_Checks) := Contains (Path, "release") or else Ends_With (Path, ".gpr")
        or else Path = "alire.toml";
      Value (Modify_Dependency_Manifest) := Ends_With (Path, ".gpr") or else Contains (Path, "alire")
        or else Contains (Path, "lock");
      return Value;
   end Build_Resources;

   function Owner_Resources (Path : String) return Action_Set is
      Padded : constant String := '/' & Path & '/';
      Value : Action_Set := [others => False];
   begin
      Value (Modify_Test_Integrity) := Contains (Padded, "/tests/") or else Contains (Padded, "/test/")
        or else Contains (Padded, "/fixtures/");
      Value (Modify_Public_API) := Ends_With (Path, ".ads");
      Value (Modify_Native_Permissions) := Contains (Padded, "/.model_runner/") or else Contains (Path, "permission")
        or else Contains (Path, "workflow") or else Path = "AGENTS.md"
        or else Contains (Padded, "/.codex/") or else Contains (Padded, "/.agents/");
      Value (Modify_Quality_Infrastructure) := Contains (Path, "quality") or else Contains (Padded, "/tools/")
        or else Contains (Padded, "/schemas/") or else Contains (Padded, "/.github/");
      Value (Modify_Security_Policy) := Contains (Path, "security");
      return Value;
   end Owner_Resources;

   procedure Classify (Path : String; Required : in out Action_Set) is
      Build : constant Action_Set := Build_Resources (Path);
      Owner : constant Action_Set := Owner_Resources (Path);
      Known : Boolean := False;
   begin
      for Action in Action_Kind loop
         if Build (Action) or else Owner (Action) then
            Known := True;
            Required (Action) := True;
         end if;
      end loop;
      if not Known then Required (Review_Unknown_Change) := True; end if;
   end Classify;

   procedure Compare (Baseline, Proposed : Inventory; Value : in out Decision) is
      Left, Right : Positive := 1;
      procedure Changed (File_Data : File_Entry) is
      begin
         Value.Changed_Files := Value.Changed_Files + 1;
         Classify (To_String (File_Data.Path), Value.Required);
      end Changed;
   begin
      while Left <= Baseline.Files.Last_Index or else Right <= Proposed.Files.Last_Index loop
         if Right > Proposed.Files.Last_Index or else
           (Left <= Baseline.Files.Last_Index and then Baseline.Files (Left).Path < Proposed.Files (Right).Path)
         then
            Changed (Baseline.Files (Left)); Left := Left + 1;
         elsif Left > Baseline.Files.Last_Index or else Proposed.Files (Right).Path < Baseline.Files (Left).Path then
            Changed (Proposed.Files (Right)); Right := Right + 1;
         else
            if Baseline.Files (Left) /= Proposed.Files (Right) then
               Changed (Proposed.Files (Right));
               if Baseline.Files (Left).Executable /= Proposed.Files (Right).Executable
                 or else Baseline.Files (Left).Executable_Bits /= Proposed.Files (Right).Executable_Bits
               then
                  Value.Required (Modify_Native_Permissions) := True;
               end if;
            end if;
            Left := Left + 1; Right := Right + 1;
         end if;
      end loop;
   end Compare;

   function Request_Binding
     (Work : Quality_Manager.Storage.Schema.Work_Item;
      Candidate : Quality_Manager.Candidates.Evidence;
      Baseline, Proposed : Inventory; Policy : Policy_Set) return String is
     (Canonical_Digest
        ([Text_Value ("qm-protected-request-v1"),
          Text_Value (Quality_Manager.Candidates.Qualification_Binding (Candidate)),
          Text_Value (To_String (Work.Project.Quality_Database_Id)),
          Number_Value (Interfaces.Unsigned_64 (Work.Project.Quality_Project_Id)),
          Text_Value (To_String (Work.Project.Canonical_Path)), Text_Value (To_String (Work.Improve_Plan_Id)),
          Number_Value (Interfaces.Unsigned_64 (Work.Improve_Revision)), Text_Value (To_String (Work.Improve_Task_Id)),
          Text_Value (To_String (Work.Improve_Content_SHA256)), Text_Value (To_String (Policy.Digest)),
          Text_Value (Inventory_Digest (Baseline)), Text_Value (Inventory_Digest (Proposed))]));

   function Known_Work (Work : Quality_Manager.Storage.Schema.Work_Item) return Boolean is
     (Work.Improve_Revision > 0 and then Present (Work.Improve_Plan_Id) and then Present (Work.Improve_Task_Id)
      and then Plan_Digest (Work.Improve_Content_SHA256) and then Present (Work.Project.Quality_Database_Id)
      and then Present (Work.Project.Canonical_Path));

   function Matches_Subject
     (Work : Quality_Manager.Storage.Schema.Work_Item;
      Candidate : Quality_Manager.Candidates.Evidence;
      Baseline, Proposed : Inventory; Policy : Policy_Set) return Boolean is
     (Work.Work_Id = Candidate.Work_Id and then
      (if Length (Work.Protection_Policy_Digest) > 0 then Work.Protection_Policy_Digest
       else Work.Effective_Policy_Digest)
        = Policy.Digest
      and then Baseline.Source_Identity = Work.Planned_Source_Fingerprint
      and then Proposed.Source_Identity = Candidate.Candidate_Source
      and then Proposed.Manifest_Digest = Candidate.Manifest_Digest);

   procedure Assess
     (Work : Quality_Manager.Storage.Schema.Work_Item;
      Candidate : Quality_Manager.Candidates.Evidence;
      Baseline, Proposed : Inventory;
      Global, Project : Policy_Set;
      Value : out Decision;
      Result : out Operation_Result) is
      Policy : constant Policy_Set := Effective_Policy (Global, Project);
   begin
      Value := (others => <>);
      Result := Quality_Manager.Candidates.Validate (Candidate, Quality_Manager.Model.Candidate_Verifying);
      if Result.Kind /= Success then return; end if;
      Result := Validate (Baseline);
      if Result.Kind /= Success then return; end if;
      Result := Validate (Proposed);
      if Result.Kind /= Success then return; end if;
      if Baseline.Version /= Proposed.Version then
         Result := Make_Result
           (Incompatible_Contract, "protection inventory versions differ", "qm.protection.inventory-version");
         return;
      end if;
      if not Known_Work (Work) or else not Present (Global.Digest) or else not Present (Project.Digest)
        or else not Matches_Subject (Work, Candidate, Baseline, Proposed, Policy)
      then
         Result := Make_Result
           (Stale_Evidence, "protection subject or policy binding differs", "qm.protection.subject");
         return;
      end if;
      Compare (Baseline, Proposed, Value);
      Value.Policy_Digest := Policy.Digest;
      Value.Request_Digest := To_Unbounded_String (Request_Binding (Work, Candidate, Baseline, Proposed, Policy));
      for Action in Action_Kind loop
         if Value.Required (Action) and then Policy.Permissions (Action) = Denied then
            Result := Make_Result
              (Authorization_Required, "protected action is denied by policy", "qm.protection.denied");
            return;
         end if;
      end loop;
      Result := Make_Result (Success);
   end Assess;

   procedure Validate_Grant
     (Stored : Quality_Manager.Storage.Stored_Entity;
      Work : Quality_Manager.Storage.Schema.Work_Item;
      Action, Content, Policy : String; Now : Interfaces.Unsigned_64;
      Expires_At : out Interfaces.Unsigned_64; Result : out Operation_Result) is
      Approval : Quality_Manager.Storage.Schema.Approval;
      use type Quality_Manager.Storage.Record_Kind;
   begin
      Expires_At := 0;
      if Stored.Kind /= Quality_Manager.Storage.Approval_Record or else not Stored.Terminal
        or else To_String (Stored.State) /= "APPROVED"
      then
         Result := Make_Result (Integrity_Error, "approval is not immutable approved evidence", "qm.protection.grant");
         return;
      end if;
      Quality_Manager.Storage.Decoding.Decode_Approval (Stored, Approval, Result);
      if Result.Kind /= Success then return; end if;
      if not Present (Approval.Approver) or else Approval.Created_At > Now
        or else Approval.Expires_At <= Now or else Approval.Expires_At <= Approval.Created_At
      then
         Result := Make_Result (Authorization_Required, "protected approval is outside its validity window",
                                "qm.protection.time");
         return;
      end if;
      Quality_Manager.Policies.Validate_Approval
        (Approval, Work.Project, To_String (Work.Improve_Plan_Id), Positive (Work.Improve_Revision),
         Content, Action, Policy, Now, Result);
      if Result.Kind = Success then Expires_At := Approval.Expires_At; end if;
   end Validate_Grant;

   procedure Check_Grant
     (Store : in out Quality_Manager.Storage.Store;
      Id : Text; Action : Action_Kind;
      Work : Quality_Manager.Storage.Schema.Work_Item;
      Now : Interfaces.Unsigned_64;
      Value : in out Decision;
      Result : out Operation_Result) is
      Stored, Rejection : Quality_Manager.Storage.Stored_Entity;
      Expires_At : Interfaces.Unsigned_64;
   begin
      Quality_Manager.Storage.Read (Store, "approval:" & To_String (Id), Stored, Result);
      if Result.Kind /= Success then return; end if;
      Quality_Manager.Storage.Read (Store, "approval-rejection:" & To_String (Id), Rejection, Result);
      if Result.Kind = Success then
         Result := Make_Result
           (Authorization_Required, "protected approval was rejected or revoked", "qm.protection.revoked");
         return;
      elsif Result.Kind /= Not_Found then return;
      end if;
      Validate_Grant
        (Stored, Work, Action_Name (Action), To_String (Value.Request_Digest), To_String (Value.Policy_Digest),
         Now, Expires_At, Result);
      if Result.Kind /= Success then return; end if;
      Value.Valid_Until := (if Value.Valid_Until = 0 then Expires_At
                           else Interfaces.Unsigned_64'Min (Value.Valid_Until, Expires_At));
      Value.Evidence_Digest := To_Unbounded_String (Canonical_Digest
        ([Text_Value (To_String (Value.Evidence_Digest)), Text_Value (Action_Name (Action)),
          Text_Value (To_String (Stored.Entity_Key)), Text_Value (To_String (Stored.Payload))]));
   end Check_Grant;

   procedure Decide_Bound
     (Store : in out Quality_Manager.Storage.Store;
      Work_Id : String;
      Observed : Quality_Manager.Candidates.Evidence;
      Use_Observed : Boolean;
      Baseline, Proposed : Inventory;
      Global, Project : Policy_Set;
      Grants : Approval_Ids;
      Now : Interfaces.Unsigned_64;
      Value : out Decision;
      Result : out Operation_Result) is
      Work : Quality_Manager.Storage.Schema.Work_Item;
      Candidate : Quality_Manager.Candidates.Evidence;
      Stored : Quality_Manager.Storage.Stored_Entity;
      Checked_Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Max
        (Now, Interfaces.Unsigned_64 (Long_Long_Integer'Max
          (0, Long_Long_Integer (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)))));
   begin
      Value := (others => <>);
      Quality_Manager.Storage.Read_Candidate (Store, Work_Id, Candidate, Result);
      if Result.Kind /= Success then return; end if;
      if Use_Observed then
         declare
            Preserved : Quality_Manager.Candidates.Evidence := Observed;
            use type Quality_Manager.Candidates.Evidence;
         begin
            Preserved.Preliminary_Report := Candidate.Preliminary_Report;
            Preserved.Target_Satisfied := Candidate.Target_Satisfied;
            if Preserved /= Candidate or else not Quality_Manager.Candidates.Preserves (Candidate, Observed) then
               Result := Make_Result
                 (Stale_Evidence, "observed protection subject replaces retained provenance",
                  "qm.protection.observed-subject");
               return;
            end if;
            Candidate := Observed;
         end;
      end if;
      Quality_Manager.Storage.Read (Store, Work_Id, Stored, Result);
      if Result.Kind /= Success then return; end if;
      if To_String (Candidate.Work_Digest) /= Quality_Manager.Candidates.Work_Digest (To_String (Stored.Payload)) then
         Result := Make_Result (Stale_Evidence, "work changed during protection evaluation", "qm.protection.work");
         return;
      end if;
      Quality_Manager.Storage.Decoding.Decode_Work (Stored, Work, Result);
      if Result.Kind /= Success then return; end if;
      Assess (Work, Candidate, Baseline, Proposed, Global, Project, Value, Result);
      if Result.Kind /= Success then return; end if;
      Value.Checked_At := Checked_Now;
      Value.Evidence_Digest := To_Unbounded_String (Canonical_Digest
        ([Text_Value ("qm-protected-decision-v1"), Text_Value (To_String (Value.Request_Digest)),
          Number_Value (Checked_Now)]));
      for Action in Action_Kind loop
         if Value.Required (Action) then
            if not Present (Grants (Action)) then
               Result := Make_Result
                 (Authorization_Required, "exact protected-resource approval is missing", "qm.protection.required");
               return;
            end if;
            Check_Grant (Store, Grants (Action), Action, Work, Checked_Now, Value, Result);
            if Result.Kind /= Success then return; end if;
         elsif Length (Grants (Action)) > 0 then
            Result := Make_Result (Invalid_Request, "approval supplied for an unrelated action", "qm.protection.extra");
            return;
         end if;
      end loop;
      Value.Evidence_Digest := To_Unbounded_String (Canonical_Digest
        ([Text_Value (To_String (Value.Evidence_Digest)), Number_Value (Value.Valid_Until)]));
      Value.Approved := True;
      Result := Make_Result (Success);
   end Decide_Bound;

   procedure Decide
     (Store : in out Quality_Manager.Storage.Store;
      Work_Id : String;
      Baseline, Proposed : Inventory;
      Global, Project : Policy_Set;
      Grants : Approval_Ids;
      Now : Interfaces.Unsigned_64;
      Value : out Decision;
      Result : out Operation_Result) is
   begin
      Decide_Bound (Store, Work_Id, (others => <>), False, Baseline, Proposed, Global, Project,
                    Grants, Now, Value, Result);
   end Decide;

   procedure Decide_Observed
     (Store : in out Quality_Manager.Storage.Store;
      Work_Id : String;
      Observed : Quality_Manager.Candidates.Evidence;
      Baseline, Proposed : Inventory;
      Global, Project : Policy_Set;
      Grants : Approval_Ids;
      Now : Interfaces.Unsigned_64;
      Value : out Decision;
      Result : out Operation_Result) is
   begin
      Decide_Bound (Store, Work_Id, Observed, True, Baseline, Proposed, Global, Project,
                    Grants, Now, Value, Result);
   end Decide_Observed;
end Quality_Manager.Protection;
