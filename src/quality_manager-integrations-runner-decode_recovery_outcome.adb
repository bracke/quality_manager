separate (Quality_Manager.Integrations.Runner)
procedure Decode_Recovery_Outcome
  (Response : JSON_CLI.Response; Expected : Quality_Manager.Recovery_Contracts.Binding;
   Original : Quality_Manager.Integration_Contracts.Binding; Authorization_Id : String;
   Value : out Recovery_Outcome; Result : out Operation_Result) is
   package R renames Quality_Manager.Recovery_Contracts;
   package C renames Quality_Manager.Integration_Contracts;
   package D renames Jsonlib.Documents;
   Document : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Decoded : Recovery_Outcome;
   Invalid_Outcome : exception;

   function Field (Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Document.Member (Document.Root, Name);
   begin
      if not D.Is_Present (Node) or else Document.Kind (Node) /= Kind then raise Invalid_Outcome; end if;
      return Node;
   end Field;

   function Text (Name : String) return String is
      Raw : constant String := Document.As_String (Field (Name, D.String_Value));
   begin
      if Raw'Length > 4_096 or else (for some Byte of Raw => Byte < ' ' or else Byte = ASCII.DEL) then
         raise Invalid_Outcome;
      end if;
      return Raw;
   end Text;

   procedure Match (Name : String; Member : R.Binding_Field) is
   begin
      if Text (Name) /= To_String (Expected (Member)) then raise Invalid_Outcome; end if;
   end Match;

   procedure Check_Bindings is
      type Fields is array (Positive range <>) of R.Binding_Field;
      Direct : constant Fields :=
        [R.Recovery_Operation, R.Integration_Operation, R.Execution_Operation, R.Preimage_SHA256,
         R.Integration_Outcome_SHA256, R.Integrated_Source, R.Failure_Id, R.Failure_SHA256,
         R.Coordinator_Policy, R.Lease_Resource, R.Lease_Owner, R.Fence];
   begin
      for Member of Direct loop Match (R.Field_Name (Member), Member); end loop;
      Match ("project_identity", R.Project);
      Match ("task_id", R.Task_Id);
      Match ("execution_generation", R.Generation);
      Match ("workspace_id", R.Workspace);
      Match ("invocation_id", R.Invocation);
      if Text ("candidate_id") /= To_String (Original (C.Candidate))
        or else Text ("authorization_id") /= Authorization_Id
        or else Text ("native_preparation_state") /= "failed"
        or else Text ("remediation_verification_state") /= "failed"
      then raise Invalid_Outcome; end if;
   end Check_Bindings;

   procedure Check_Restoration is
      State : constant String := Text ("restoration_state");
   begin
      Decoded.Resulting_Source := To_Unbounded_String (Text ("resulting_source"));
      if State = "restored" then
         if Response.Status.Kind /= Success or else Response.Exit_Status /= 0
           or else Decoded.Resulting_Source /= Original (C.Baseline)
         then raise Invalid_Outcome; end if;
         Decoded.State := Restored;
      elsif State in "aborted" | "intervention_required" then
         if Response.Status.Kind /= Negative_Result or else Response.Exit_Status = 0 then
            raise Invalid_Outcome;
         end if;
         Decoded.State := (if State = "aborted" then Aborted else Intervention_Required);
      else
         Result := Make_Result
           (Incompatible_Contract, "unsupported native restoration state", "qm.runner.recovery-state");
      end if;
   end Check_Restoration;
begin
   Value := (others => <>);
   Result := Make_Result (Integrity_Error, "recovery provenance is incomplete", "qm.runner.recovery-original");
   if not R.Matches_Integration (Expected, Original) or else Authorization_Id'Length /= 64
     or else (for some Byte of Authorization_Id => Byte not in '0' .. '9' | 'a' .. 'f')
   then return; end if;
   if Response.Status.Kind not in Success | Negative_Result then Result := Response.Status; return; end if;
   Jsonlib.Parsers.Parse
     (To_String (Response.Document), Document, Error,
      (Max_Depth => 2, Max_Length => 65_536, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
   if Jsonlib.Errors.Failed (Error) or else Document.Kind (Document.Root) /= D.Object_Value
     or else Document.Length (Document.Root) /= 25
   then raise Invalid_Outcome; end if;
   if Document.As_Integer (Field ("schema_version", D.Integer_Value)) /= 1
     or else Text ("kind") /= "qualified-recovery-outcome-v1"
   then
      Result := Make_Result
        (Incompatible_Contract, "unsupported native recovery outcome", "qm.runner.recovery-version");
      return;
   end if;
   Check_Bindings;
   Result := Make_Result (Success);
   Check_Restoration;
   if Result.Kind = Success then Value := Decoded; end if;
exception
   when Invalid_Outcome | Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result
        (Integrity_Error, "native recovery outcome bindings disagree", "qm.runner.recovery-outcome");
end Decode_Recovery_Outcome;
