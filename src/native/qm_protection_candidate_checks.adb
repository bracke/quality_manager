with Ada.Calendar;
with Ada.Calendar.Conversions;
with Interfaces;
with Jsonlib.Documents;
with Jsonlib.Serializers;
with Quality_Manager.Candidates;
with Quality_Manager.Model;
with Quality_Manager.Integrations.Runner.Source_Inventories;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;

package body QM_Protection_Candidate_Checks is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;
   use type Quality_Manager.Model.Work_State;
   package C renames Quality_Manager.Candidates;
   package O renames QM_Owner_Candidate_Checks;
   package P renames Quality_Manager.Protection;
   package Q renames Quality_Manager.Qualification;
   package S renames Quality_Manager.Storage;
   package SI renames Quality_Manager.Integrations.Runner.Source_Inventories;
   Refused : exception;

   function Is_Present (Value : Report) return Boolean is (Value.Present);
   function Witness_Of (Value : Report) return Q.Witness is (Value.Witness);
   function Payload (Value : Report) return String is (To_String (Value.JSON));
   function Decision_Of (Value : Report) return P.Decision is
   begin
      if not Value.Present then raise Constraint_Error with "protection observation is absent"; end if;
      return Value.Protected_Decision;
   end Decision_Of;

   function Clock return Interfaces.Unsigned_64 is
     (Interfaces.Unsigned_64 (Long_Long_Integer'Max
        (0, Long_Long_Integer (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)))));

   procedure Inspect
     (Coordinator_Path : String; Owners : O.Report;
      Runner : Quality_Manager.Integrations.Runner.Adapter; Inventory_Executable : String;
      Global, Project : Quality_Manager.Policies.Policy_Set; Grants : P.Approval_Ids;
      Value : out Report; Result : out Operation_Result) is
      Store : S.Store;
      Work : S.Schema.Work_Item;
      Stored, Repeated : S.Stored_Entity;
      Candidate, Retained : C.Evidence;
      Native : SI.Report;
      Decision : P.Decision;
      Observed : Report;
      Started, Deadline : Interfaces.Unsigned_64;
      Policy : Unbounded_String;
      Closed : Operation_Result;

      procedure Need (Condition : Boolean; Detail : String) is
      begin
         if not Condition then
            Result := Make_Result (Stale_Evidence, Detail, "qm.protection-owner.binding");
            raise Refused;
         end if;
      end Need;

      procedure Check_Result is
      begin
         if Result.Kind /= Success then raise Refused; end if;
      end Check_Result;

      procedure Check_Owners is
         type Gates is array (Positive range <>) of Q.Gate_Kind;
         use type Q.Producer_Kind;
      begin
         for Gate of Gates'[Q.Freshness, Q.Scope, Q.Target, Q.Regression] loop
            declare
               Witness : constant Q.Witness := O.Witness_Of (Owners, Gate);
            begin
               Need (Witness.Version = 1 and then Witness.Producer = Q.Expected_Producer (Gate)
                     and then Witness.Subject_Digest = C.Qualification_Binding (Candidate)
                     and then Witness.Policy_Digest = Policy and then Witness.Observed_At <= Started
                     and then Witness.Valid_Until > Started,
                     "owner observation is stale or names another subject or policy");
               Deadline := Interfaces.Unsigned_64'Min (Deadline, Witness.Valid_Until);
            end;
         end loop;
      end Check_Owners;

      procedure Check_Source is
         Current : SI.Report;
      begin
         SI.Inspect (Runner, Inventory_Executable, To_String (Work.Project.Canonical_Path),
                     To_String (Work.Planned_Source_Fingerprint), Candidate, Current, Result);
         Check_Result;
         Need (SI.Identity (Current) = SI.Identity (Native),
               "complete original or candidate source changed after the owner observation");
      end Check_Source;

      procedure Recheck_Coordinator is
         Current : C.Evidence;
      begin
         S.Read (Store, To_String (Work.Work_Id), Repeated, Result);
         Check_Result;
         S.Read_Candidate (Store, To_String (Work.Work_Id), Current, Result);
         Check_Result;
         Need (Repeated.Payload = Stored.Payload and then Repeated.State = Stored.State
               and then Repeated.Generation = Stored.Generation and then C.Encode (Current) = C.Encode (Retained),
               "retained work or measured candidate changed during protection inspection");
      end Recheck_Coordinator;

      procedure Assemble is
         package D renames Jsonlib.Documents;
         Doc : D.Document;
         Root : constant D.Node := Doc.New_Object;
         Permissions : constant D.Node := Doc.New_Array;
         procedure Text (Name, Raw : String) is
         begin
            Doc.Insert (Root, Name, Doc.New_String (Raw));
         end Text;
      begin
         Doc.Set_Root (Root);
         Doc.Insert (Root, "schema_version", Doc.New_Integer (1));
         Text ("kind", "protection-candidate-observation-v1");
         Text ("candidate", C.Encode (Candidate));
         Text ("owner_observations", O.Payload (Owners));
         Text ("native_source_capture", SI.Identity (Native));
         Text ("request_digest", To_String (Decision.Request_Digest));
         Text ("permission_policy", To_String (Decision.Policy_Digest));
         Text ("qualification_policy", To_String (Policy));
         Text ("evidence_digest", To_String (Decision.Evidence_Digest));
         Doc.Insert (Root, "changed_files", Doc.New_Integer (Long_Long_Integer (Decision.Changed_Files)));
         Doc.Insert (Root, "observed_at", Doc.New_Integer (Long_Long_Integer (Decision.Checked_At)));
         Doc.Insert (Root, "valid_until", Doc.New_Integer (Long_Long_Integer (Deadline)));
         for Action in Quality_Manager.Policies.Action_Kind loop
            if Decision.Required (Action) then
               declare
                  Node : constant D.Node := Doc.New_Object;
               begin
                  Doc.Insert (Node, "action", Doc.New_String (P.Action_Name (Action)));
                  Doc.Insert (Node, "approval", Doc.New_String (To_String (Grants (Action))));
                  Doc.Append (Permissions, Node);
               end;
            end if;
         end loop;
         Doc.Insert (Root, "required_permissions", Permissions);
         Observed.JSON := To_Unbounded_String (Jsonlib.Serializers.To_String (Doc));
         Need (Length (Observed.JSON) <= 64 * 1_024 * 1_024, "complete protection audit exceeds its bound");
         Observed.Witness :=
           (Version => 1, Producer => Q.Protection_Evaluator, State => Q.Satisfied,
            Subject_Digest => To_Unbounded_String (C.Qualification_Binding (Candidate)), Policy_Digest => Policy,
            Evidence_Id => Decision.Request_Digest, Evidence_Digest => Decision.Evidence_Digest,
            Observed_At => Decision.Checked_At, Valid_Until => Deadline);
         Observed.Protected_Decision := Decision;
         Observed.Present := True;
      end Assemble;
   begin
      Value := (others => <>);
      Result := Make_Result (Not_Ready, "owner observations are missing", "qm.protection-owner.missing");
      if not O.Is_Present (Owners) then return; end if;
      Candidate := O.Candidate_Of (Owners);
      Native := O.Inventories (Owners);
      Started := Clock;
      Need (Started <= Interfaces.Unsigned_64'Last - 120, "protection observation clock exceeds its bound");
      Deadline := Started + 120;
      S.Open (Store, Coordinator_Path, Writable => False, Result => Result);
      Check_Result;
      S.Decoding.Read_Work (Store, To_String (Candidate.Work_Id), Work, Result);
      Check_Result;
      S.Read (Store, To_String (Candidate.Work_Id), Stored, Result);
      Check_Result;
      S.Read_Candidate (Store, To_String (Candidate.Work_Id), Retained, Result);
      Check_Result;
      Need (Work.State = Quality_Manager.Model.Candidate_Verifying,
            "protection owner requires the current candidate verification stage");
      Policy := To_Unbounded_String (Q.Policy_Binding
        (To_String (Work.Effective_Policy_Digest), To_String (Work.Protection_Policy_Digest)));
      Check_Owners;
      Check_Source;
      P.Decide_Observed (Store, To_String (Work.Work_Id), Candidate, SI.Original (Native), SI.Proposed (Native),
                         Global, Project, Grants, Clock, Decision, Result);
      Check_Result;
      Need (Decision.Approved, "protection evaluator supplied no approved decision");
      if Decision.Valid_Until > 0 then
         Deadline := Interfaces.Unsigned_64'Min (Deadline, Decision.Valid_Until);
      end if;
      Check_Source;
      Recheck_Coordinator;
      Need (Clock >= Started and then Clock < Deadline, "protection observation validity expired");
      Assemble;
      S.Close (Store, Closed);
      Need (Closed.Kind = Success, "coordinator protection inspection could not close");
      Value := Observed;
      Result := Make_Result (Success);
   exception
      when Refused =>
         S.Close (Store, Closed);
         Value := (others => <>);
      when Constraint_Error =>
         S.Close (Store, Closed);
         Value := (others => <>);
         Result := Make_Result (Integrity_Error, "complete owner protection evidence is unavailable",
                                "qm.protection-owner.evidence");
   end Inspect;
end QM_Protection_Candidate_Checks;
