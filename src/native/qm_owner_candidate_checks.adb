with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Exceptions;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada_Quality.Assessment_Operations;
with Ada_Quality.Candidate_Sources;
with Ada_Quality.History;
with Ada_Quality.Operation_Inputs;
with Ada_Quality.Reporting.Candidates;
with Improve.Candidate_Sources;
with Improve.Model;
with Improve.Operations;
with Improve.Operations.Verification;
with Improve.Source_Bindings;
with Improve.Storage;
with Improve.Verification.Candidates;
with Interfaces;
with Jsonlib.Documents;
with Jsonlib.Serializers;
with QM_Candidate_Scope;
with Quality_Manager.Identities;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Model;
with Quality_Manager.Source_Bindings;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;

package body QM_Owner_Candidate_Checks is
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;
   use type Improve.Model.Quality_Outcome;
   use type Improve.Source_Bindings.Snapshot;
   use type Ada_Quality.History.Comparison_Status;
   use type Ada_Quality.Assessment_Operations.Request_Digest;
   package S renames Quality_Manager.Storage;
   package C renames Quality_Manager.Candidates;
   package Q renames Quality_Manager.Qualification;
   package O renames Ada_Quality.Assessment_Operations;
   package RC renames Ada_Quality.Reporting.Candidates;
   package IC renames Improve.Verification.Candidates;
   package SI renames Quality_Manager.Integrations.Runner.Source_Inventories;
   package I renames Quality_Manager.Identities;
   package D renames Jsonlib.Documents;
   Refused : exception;

   function Clock return Interfaces.Unsigned_64 is
     (Interfaces.Unsigned_64 (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));

   procedure Inspect
     (Coordinator_Path, Work_Id, State_Path, Quality_Path, Native_Runner, Inventory_Executable : String;
      Inherited_Policy : Ada_Quality.Policy.Quality_Policy; Settings : Improve.Config.Settings;
      Value : out Report; Result : out Operation_Result) is
      Coordinator : S.Store;
      Closed : Operation_Result;
      Raw_Work : S.Stored_Entity;
      Work : S.Schema.Work_Item;
      Candidate, Previous : C.Evidence;
      Owner_State : Improve.Storage.Store;
      Plan : Improve.Model.Plan_Revision;
      Binding : Quality_Manager.Source_Bindings.Binding;
      Before, After : Improve.Source_Bindings.Snapshot;
      Expected : IC.Acceptance_Contract;
      Target : IC.Preliminary_Report;
      Comparison : RC.Comparison_Report;
      Scope : QM_Candidate_Scope.Report;
      Native : SI.Report;
      Runner : Quality_Manager.Integrations.Runner.Adapter;
      --  Collection includes several independent full source walks.
      --  Only the final rechecked observation is eligible for use.
      Collection_Limit : constant Interfaces.Unsigned_64 := 600;
      Validity : constant Interfaces.Unsigned_64 := 120;
      Started : Interfaces.Unsigned_64 := 0;
      Finished : Interfaces.Unsigned_64;
      Manifest : O.Manifest_Digest;
      Request : O.Request_Digest;
      Policy : Unbounded_String;
      Observed : Report;

      procedure Need (Condition : Boolean; Detail : String) is
      begin
         if not Condition then
            Result := Make_Result (Integrity_Error, Detail, "qm.owner-checks.binding");
            raise Refused;
         end if;
      end Need;

      procedure Check_Result is
      begin
         if Result.Kind /= Success then raise Refused; end if;
      end Check_Result;

      procedure Read_Coordinator is
      begin
         S.Open (Coordinator, Coordinator_Path, Writable => False, Result => Result);
         Check_Result;
         S.Read (Coordinator, Work_Id, Raw_Work, Result);
         Check_Result;
         S.Decoding.Read_Work (Coordinator, Work_Id, Work, Result);
         Check_Result;
         S.Read_Candidate (Coordinator, Work_Id, Candidate, Result);
         Check_Result;
         S.Close (Coordinator, Closed);
         Need (Closed.Kind = Success, "coordinator read snapshot could not close");
         Need (Raw_Work.State = Quality_Manager.Model.Candidate_Verifying'Image,
               "owner inspection requires exact work awaiting candidate verification");
         Need (Candidate.Work_Id = Work.Work_Id and then
               To_String (Candidate.Work_Digest) = C.Work_Digest (To_String (Raw_Work.Payload)),
               "candidate does not bind complete retained work");
         Previous := Candidate;
         Quality_Manager.Source_Bindings.Decode (To_String (Work.Owner_Source_Binding), Binding, Result);
         Check_Result;
      end Read_Coordinator;

      procedure Read_Plan is
      begin
         Need (Work.Improve_Revision > 0 and then Work.Baseline_Assessment_Run > 0,
               "exact originating plan revision and baseline are missing");
         Improve.Config.Validate (Settings);
         Improve.Storage.Open (Owner_State, State_Path, Writable => False,
                               Limits => Improve.Operations.Storage_Limits (Settings));
         Plan := Improve.Storage.Load
           (Owner_State, To_String (Work.Improve_Plan_Id), Positive (Work.Improve_Revision),
            Improve.Operations.Storage_Limits (Settings));
         Improve.Storage.Close (Owner_State);
         Need (Improve.Model.Plan_Content_Fingerprint (Plan) = Work.Improve_Content_SHA256,
               "originating plan content differs from immutable work");
         Need (Plan.Project.Id = Work.Project.Quality_Project_Id
               and then To_String (Plan.Project.Database_Id) = Ada.Directories.Full_Name (Quality_Path)
               and then Plan.Project.Path = Work.Project.Canonical_Path,
               "originating plan belongs to another database-qualified project");
         Need (Plan.Baseline.Run_Id = Work.Baseline_Assessment_Run
               and then Plan.Baseline.Source_Id = Work.Planned_Source_Fingerprint
               and then Plan.Baseline.Policy_Id = Work.Effective_Policy_Digest,
               "originating plan baseline differs from retained work");
      end Read_Plan;

      procedure Match_Owner (Snapshot : Improve.Source_Bindings.Snapshot) is
      begin
         Need (Snapshot.Quality_Source = Binding.Assessment_Source, "current AQ source differs from retained work");
         Need (Snapshot.Working_Source = Binding.Working_Source, "current working source differs from retained work");
         Need (Snapshot.Native_Source = Binding.Native_Source, "current native source differs from retained work");
         Need (Snapshot.Native_Project = Binding.Native_Project, "current native project differs from retained work");
         Need (Snapshot.Native_Policy = Binding.Native_Policy, "current native policy differs from retained work");
         Need (Snapshot.Working_Source = Plan.Working_Source_Id
               and then Snapshot.Native_Source = Plan.Native_Source_Id
               and then Snapshot.Native_Project = Plan.Native_Project_Id
               and then Snapshot.Native_Policy = Plan.Native_Policy_Id,
               "current source owner identities differ from the originating plan");
      end Match_Owner;

      procedure Check_Inputs is
      begin
         Need (Ada_Quality.Policy.Fingerprint (Inherited_Policy) = Work.Effective_Policy_Digest,
               "inherited effective policy differs from immutable work");
         Need (O.Parse_Manifest_Digest (To_String (Candidate.Manifest_Digest), Manifest)
               and then O.Parse_Request_Digest (To_String (Candidate.Request_Digest), Request),
               "candidate measurement bindings are absent or malformed");
         Before := Improve.Source_Bindings.Capture
           (To_String (Work.Project.Canonical_Path), State_Path, To_String (Work.Planned_Source_Fingerprint),
            Improve.Config.Evidence_Limits_Of (Settings), To_String (Binding.Native_Source),
            To_String (Candidate.Native.Workspace_Id));
         Match_Owner (Before);
         Need (Candidate.Native.Project_Id = Before.Native_Project
               and then (Candidate.Native.Source_Fingerprint = Before.Native_Source
                         or else Candidate.Native.Source_Fingerprint = Before.Content_Source)
               and then Candidate.Native.Execution_Policy = Before.Native_Policy,
               "candidate native source ownership differs from the original project");
      end Check_Inputs;

      procedure Read_Target is
         Generation : constant String := Ada.Strings.Fixed.Trim (Candidate.Native.Generation'Image, Ada.Strings.Both);
         Passed : Boolean;
      begin
         Expected :=
           (Version => 1, Plan_Id => Plan.Plan_Id, Plan_Fingerprint => Plan.Fingerprint,
            Task_Id => Work.Improve_Task_Id,
            Task_Contract => To_Unbounded_String
              (Improve.Model.Effective_Task_Contract_Fingerprint (Plan, Work.Improve_Task_Id)),
            Plan_Revision => Plan.Revision, Native_Identity => Candidate.Candidate_Id,
            Execution => (Candidate.Native.Project_Id, Candidate.Native.Task_Id, To_Unbounded_String (Generation),
                          Candidate.Native.Workspace_Id, Candidate.Native.Invocation_Id),
            Manifest => Manifest, Assessment_Run => Candidate.Assessment_Run, Request_Digest => Request);
         Target := Improve.Operations.Verification.Run_Candidate
           (State_Path, Quality_Path, Native_Runner, Expected, Inherited_Policy, Settings);
         Passed := IC.Comparable (Target) and then IC.Conclusion (Target).Outcome = Improve.Model.Verified;
         if Length (Candidate.Preliminary_Report) > 0 then
            Need (Candidate.Preliminary_Report = IC.Identity (Target) and then Candidate.Target_Satisfied = Passed,
                  "an established preliminary conclusion was substituted");
         else
            Need (not Candidate.Target_Satisfied, "candidate claims target success without an owner report");
            Candidate.Preliminary_Report := To_Unbounded_String (IC.Identity (Target));
            Candidate.Target_Satisfied := Passed;
         end if;
         Need (C.Preserves (Previous, Candidate), "owner preliminary observation changed immutable candidate evidence");
      end Read_Target;

      procedure Read_Comparison is
         Session : Ada_Quality.Reporting.Session;
      begin
         Ada_Quality.Reporting.Open (Session, Quality_Path, Improve.Operations.Quality_Load_Limits (Settings));
         declare
            Identity_Matches : constant Boolean := Ada_Quality.Reporting.Database_Identity (Session)
              = To_String (Work.Project.Quality_Database_Id);
         begin
            if not Identity_Matches then
               Ada_Quality.Reporting.Close (Session);
               Need (False, "candidate quality store has a different durable database identity");
            end if;
         end;
         Comparison := RC.Compare
           (Session, Positive (Work.Baseline_Assessment_Run), Positive (Candidate.Assessment_Run),
            To_String (Candidate.Candidate_Id), Manifest, Request);
         Ada_Quality.Reporting.Close (Session);
         Need (RC.Original_Request (Comparison) = Request, "comparison substituted the original request");
      end Read_Comparison;

      procedure Read_Source_And_Scope is
         Resolution : constant Improve.Candidate_Sources.Resolution := Improve.Candidate_Sources.Resolve
           (To_String (Work.Project.Canonical_Path), To_String (Candidate.Candidate_Id), Native_Runner, Manifest);
      begin
         Quality_Manager.Integrations.Runner.Initialize
           (Runner, Native_Runner, To_String (Work.Project.Canonical_Path));
         SI.Inspect
           (Runner, Inventory_Executable, To_String (Work.Project.Canonical_Path),
            To_String (Work.Planned_Source_Fingerprint), Candidate, Native, Result);
         Check_Result;
         Need (SI.Candidate_Root (Native) = Ada_Quality.Candidate_Sources.Source_Path (Resolution.Subject),
               "native inventory and AQ subject resolve to different exports");
         Need (Ada_Quality.Candidate_Sources.Fingerprint (Resolution.Subject) = To_String (Candidate.Candidate_Source),
               "native inventory subject differs from the measured AQ source");
         Need (Ada_Quality.Operation_Inputs.Match (IC.Request (Target), Inherited_Policy, Resolution.Subject)
               and then Ada_Quality.Candidate_Sources.Is_Current (Resolution.Subject),
               "candidate policy, source, dependencies, toolchain or producer changed");
         Scope := QM_Candidate_Scope.Inspect
           (State_Path, To_String (Work.Improve_Plan_Id), Positive (Work.Improve_Revision),
            To_String (Work.Improve_Content_SHA256), To_String (Work.Improve_Task_Id),
            SI.Original (Native), SI.Proposed (Native));
      end Read_Source_And_Scope;

      procedure Recheck_Source is
         Repeated : SI.Report;
      begin
         After := Improve.Source_Bindings.Capture
           (To_String (Work.Project.Canonical_Path), State_Path, To_String (Work.Planned_Source_Fingerprint),
            Improve.Config.Evidence_Limits_Of (Settings), To_String (Binding.Native_Source),
            To_String (Candidate.Native.Workspace_Id));
         Match_Owner (After);
         Need (After = Before, "source owner identities changed during observation");
         SI.Inspect
           (Runner, Inventory_Executable, To_String (Work.Project.Canonical_Path),
            To_String (Work.Planned_Source_Fingerprint), Candidate, Repeated, Result);
         Check_Result;
         Need (SI.Identity (Repeated) = SI.Identity (Native),
               "complete original or candidate source changed during owner observation");
      end Recheck_Source;

      procedure Recheck_Coordinator is
         Current : S.Stored_Entity;
         Retained : C.Evidence;
      begin
         S.Open (Coordinator, Coordinator_Path, Writable => False, Result => Result);
         Check_Result;
         S.Read (Coordinator, Work_Id, Current, Result);
         Check_Result;
         S.Read_Candidate (Coordinator, Work_Id, Retained, Result);
         Check_Result;
         S.Close (Coordinator, Closed);
         Need (Closed.Kind = Success, "coordinator recheck could not close");
         Need (Current.Payload = Raw_Work.Payload and then Current.State = Raw_Work.State
               and then Current.Generation = Raw_Work.Generation and then C.Encode (Retained) = C.Encode (Previous),
               "retained work or candidate changed during owner observation");
      end Recheck_Coordinator;

      procedure Recheck_Quality is
         Original : constant String := RC.Identity (Comparison);
      begin
         Read_Comparison;
         Need (RC.Identity (Comparison) = Original, "baseline or candidate measurement changed during observation");
      end Recheck_Quality;

      procedure Witness (Gate : Q.Gate_Kind; Producer : Q.Producer_Kind; Passed : Boolean; Id, Digest : String) is
      begin
         Observed.Gates (Gate) :=
           (Version => 1, Producer => Producer, State => (if Passed then Q.Satisfied else Q.Rejected),
            Subject_Digest => To_Unbounded_String (C.Qualification_Binding (Candidate)), Policy_Digest => Policy,
            Evidence_Id => To_Unbounded_String (Id), Evidence_Digest => To_Unbounded_String (Digest),
            Observed_At => Finished, Valid_Until => Finished + Validity);
      end Witness;

      procedure Assemble is
         Verdict : constant Ada_Quality.Reporting.Project_Comparison := RC.Conclusion (Comparison);
         Doc : D.Document;
         Root : constant D.Node := Doc.New_Object;
         Gates : constant D.Node := Doc.New_Array;
         Rejected : constant D.Node := Doc.New_Array;
         Fresh : constant String := I.Canonical_Digest
           ([I.Text_Value ("qm-owner-source-observation-v1"), I.Text_Value (SI.Identity (Native)),
             I.Text_Value (To_String (Before.Quality_Source)), I.Text_Value (To_String (Before.Working_Source)),
             I.Text_Value (To_String (Before.Native_Source)), I.Text_Value (To_String (Before.Native_Project)),
             I.Text_Value (To_String (Before.Native_Policy)), I.Text_Value (O.Image (Request))]);
         procedure Text (Name, Content : String) is
         begin
            Doc.Insert (Root, Name, Doc.New_String (Content));
         end Text;
         procedure Gate_Facts (Gate : Q.Gate_Kind) is
            Item : constant Q.Witness := Observed.Gates (Gate);
            Node : constant D.Node := Doc.New_Object;
            procedure Add (Name, Content : String) is
            begin
               Doc.Insert (Node, Name, Doc.New_String (Content));
            end Add;
         begin
            Add ("gate", Gate'Image);
            Add ("producer", Item.Producer'Image);
            Add ("state", Item.State'Image);
            Add ("subject_digest", To_String (Item.Subject_Digest));
            Add ("policy_digest", To_String (Item.Policy_Digest));
            Add ("evidence_id", To_String (Item.Evidence_Id));
            Add ("evidence_digest", To_String (Item.Evidence_Digest));
            Add ("witness_digest", Q.Witness_Digest (Gate, Item));
            Doc.Insert (Node, "observed_at", Doc.New_Integer (Long_Long_Integer (Item.Observed_At)));
            Doc.Insert (Node, "valid_until", Doc.New_Integer (Long_Long_Integer (Item.Valid_Until)));
            Doc.Append (Gates, Node);
         end Gate_Facts;
      begin
         Policy := To_Unbounded_String (Q.Policy_Binding
           (To_String (Work.Effective_Policy_Digest), To_String (Work.Protection_Policy_Digest)));
         Witness (Q.Freshness, Q.Source_Owner, True, "owner-source-capture:" & Fresh, Fresh);
         Witness (Q.Scope, Q.Improve_Scope, QM_Candidate_Scope.Accepted (Scope),
                  "owner-task-scope:" & QM_Candidate_Scope.Identity (Scope), QM_Candidate_Scope.Identity (Scope));
         Witness (Q.Target, Q.Improve_Acceptance, Candidate.Target_Satisfied, IC.Identity (Target),
                  I.Canonical_Digest ([I.Text_Value ("owner-target"), I.Text_Value (IC.Identity (Target))]));
         Witness (Q.Regression, Q.Quality_Comparison,
                  Verdict.Selection.Status = Ada_Quality.History.Comparison_Available and then Verdict.Changes.Is_Empty,
                  "candidate-comparison:" & RC.Identity (Comparison), RC.Identity (Comparison));
         if Verdict.Selection.Status /= Ada_Quality.History.Comparison_Available then
            Observed.Gates (Q.Regression).State := Q.Unresolved;
         end if;
         if not IC.Comparable (Target) or else IC.Conclusion (Target).Outcome not in
           Improve.Model.Verified | Improve.Model.Partially_Resolved | Improve.Model.Still_Failing
           | Improve.Model.Regressed
         then
            Observed.Gates (Q.Target).State := Q.Unresolved;
         end if;
         Doc.Set_Root (Root);
         Doc.Insert (Root, "schema_version", Doc.New_Integer (1));
         Text ("kind", "owner-candidate-observations-v1");
         Text ("candidate", C.Encode (Candidate));
         Text ("native_source_capture", SI.Payload (Native));
         Text ("freshness_identity", Fresh);
         Text ("scope_identity", QM_Candidate_Scope.Identity (Scope));
         Text ("target_identity", IC.Identity (Target));
         Text ("comparison_identity", RC.Identity (Comparison));
         Text ("comparison_status", Verdict.Selection.Status'Image);
         Doc.Insert (Root, "regression_count", Doc.New_Integer (Long_Long_Integer (Verdict.Changes.Length)));
         Doc.Insert (Root, "scope_accepted", Doc.New_Boolean (QM_Candidate_Scope.Accepted (Scope)));
         Doc.Insert (Root, "changed_files", Doc.New_Integer (Long_Long_Integer
           (QM_Candidate_Scope.Changed_Files (Scope))));
         for Path of QM_Candidate_Scope.Rejected_Paths (Scope) loop
            Doc.Append (Rejected, Doc.New_String (To_String (Path)));
         end loop;
         Doc.Insert (Root, "rejected_paths", Rejected);
         for Gate in Q.Gate_Kind loop
            case Gate is
               when Q.Freshness | Q.Scope | Q.Target | Q.Regression => Gate_Facts (Gate);
               when others => null;
            end case;
         end loop;
         Doc.Insert (Root, "observations", Gates);
         Observed.JSON := To_Unbounded_String (Jsonlib.Serializers.To_String (Doc));
         Need (Length (Observed.JSON) <= 32 * 1_024 * 1_024, "complete owner observation exceeds audit envelope bound");
         Observed.Candidate := Candidate;
         Observed.Source := Native;
         Observed.Present := True;
      end Assemble;
   begin
      Value := (others => <>);
      Result := Make_Result (Not_Ready, "owner observations are missing", "qm.owner-checks.missing");
      Read_Coordinator;
      Started := Clock;
      Need (Started <= Interfaces.Unsigned_64'Last - Collection_Limit - Validity,
            "owner observation clock cannot represent validity");
      Read_Plan;
      Check_Inputs;
      Read_Target;
      Read_Comparison;
      Read_Source_And_Scope;
      Recheck_Source;
      Recheck_Quality;
      Recheck_Coordinator;
      Finished := Clock;
      Need (Finished >= Started and then Finished < Started + Collection_Limit,
            "owner evidence collection exceeded its deadline");
      Assemble;
      Value := Observed;
      Result := Make_Result (Success);
   exception
      when Refused =>
         S.Close (Coordinator, Closed);
         Improve.Storage.Close (Owner_State);
         Value := (others => <>);
      when Failure : Improve.Data_Error | Improve.Dependency_Error | Improve.Argument_Error
        | Ada_Quality.Reporting.Reporting_Error | Ada_Quality.Candidate_Sources.Incompatible_Candidate
        | QM_Candidate_Scope.Inspection_Error | O.Invalid_Request | Constraint_Error =>
         S.Close (Coordinator, Closed);
         Improve.Storage.Close (Owner_State);
         Value := (others => <>);
         declare
            Detail : constant String := Ada.Exceptions.Exception_Message (Failure);
         begin
            Result := Make_Result
              (Integrity_Error, "exact owner candidate evidence is unavailable or changed: "
               & Detail (Detail'First .. Detail'First + Natural'Min (Detail'Length, 1_024) - 1),
               "qm.owner-checks.evidence");
         end;
   end Inspect;

   function Is_Present (Value : Report) return Boolean is (Value.Present);
   function Payload (Value : Report) return String is (To_String (Value.JSON));
   function Witness_Of (Value : Report; Gate : Q.Gate_Kind) return Q.Witness is (Value.Gates (Gate));

   function Inventories (Value : Report) return SI.Report is
   begin
      if not Value.Present then raise Constraint_Error with "owner report is absent"; end if;
      return Value.Source;
   end Inventories;

   function Candidate_Of (Value : Report) return C.Evidence is
   begin
      if not Value.Present then raise Constraint_Error with "owner report is absent"; end if;
      return Value.Candidate;
   end Candidate_Of;
end QM_Owner_Candidate_Checks;
