with Jsonlib.Serializers;

separate (Quality_Manager.Integrations.Runner)
procedure Decode_Qualified_Outcome
  (Response : JSON_CLI.Response; Expected : Quality_Manager.Integration_Contracts.Binding;
   Value : out Qualified_Outcome; Result : out Operation_Result) is
   package C renames Quality_Manager.Integration_Contracts;
   package D renames Jsonlib.Documents;
   Document : D.Document;
   Decoded : Qualified_Outcome;
   Native : JSON_CLI.Response := Response;
   Invalid_Outcome : exception;

   function Field (Parent : D.Node; Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Document.Member (Parent, Name);
   begin
      if not D.Is_Present (Node) or else Document.Kind (Node) /= Kind then raise Invalid_Outcome; end if;
      return Node;
   end Field;

   function Text (Name : String) return String is
      Raw : constant String := Document.As_String (Field (Document.Root, Name, D.String_Value));
   begin
      if Raw'Length > 4_096 or else (for some Byte of Raw => Byte < ' ' or else Byte = ASCII.DEL) then
         raise Invalid_Outcome;
      end if;
      return Raw;
   end Text;

   procedure Match (Name : String; Member : C.Binding_Field) is
   begin
      if Text (Name) /= To_String (Expected (Member)) then raise Invalid_Outcome; end if;
   end Match;

   procedure Check_Outer_Bindings is
   begin
      Match ("integration_operation", C.Integration_Operation);
      Match ("execution_operation", C.Execution_Operation);
      Match ("candidate_id", C.Candidate);
      Match ("project_identity", C.Project);
      Match ("task_id", C.Task_Id);
      Match ("execution_generation", C.Generation);
      Match ("workspace_id", C.Workspace);
      Match ("invocation_id", C.Invocation);
      Match ("qualification_id", C.Qualification);
      Match ("qualification_sha256", C.Qualification_SHA256);
      Match ("coordinator_policy", C.Coordinator_Policy);
      Match ("lease_resource", C.Lease_Resource);
      Match ("lease_owner", C.Lease_Owner);
      Match ("fence", C.Fence);
      if Text ("workspace_state") /= "integrated" then raise Invalid_Outcome; end if;
   end Check_Outer_Bindings;

   function Native_Matches return Boolean is
      Snapshot : Task_Snapshot renames Decoded.Snapshot;
      function Workspace_Matches return Boolean is
        ((Snapshot.Workspace_Id = Expected (C.Workspace) and then To_String (Snapshot.Workspace_State) = "integrated")
         or else (Length (Snapshot.Workspace_Id) = 0 and then To_String (Snapshot.Workspace_State) =
           (if To_String (Snapshot.Core_State) = "complete" then "integrated" else "none")));
   begin
      return Snapshot.Operation_Id = Expected (C.Execution_Operation)
        and then Snapshot.Project_Identity = Expected (C.Project) and then Snapshot.Task_Id = Expected (C.Task_Id)
        and then Snapshot.Task_Revision = Expected (C.Task_Revision)
        and then Snapshot.Execution_Policy = Expected (C.Execution_Policy)
        and then Snapshot.Execution_Generation = Expected (C.Generation)
        and then Workspace_Matches and then To_String (Snapshot.Native_Result) = "integrated"
        and then Length (Snapshot.Audit_Reference) > 0 and then Length (Snapshot.Source_Fingerprint) > 0;
   end Native_Matches;

   procedure Check_Verification is
      State : constant String := Text ("verification_state");
   begin
      Decoded.Verification_Id := To_Unbounded_String (Text ("verification_id"));
      if State = "succeeded" then
         if Length (Decoded.Verification_Id) = 0 or else To_String (Decoded.Snapshot.Core_State) /= "complete"
           or else Decoded.Snapshot.State /= Completed_State
         then raise Invalid_Outcome; end if;
         Decoded.Verification := Succeeded_Verification;
      elsif State = "failed" then
         if To_String (Decoded.Snapshot.Core_State) not in "failed" | "rejected"
           or else Decoded.Snapshot.State /= Failed_State
         then raise Invalid_Outcome; end if;
         Decoded.Verification := Failed_Verification;
      elsif State = "unavailable" then
         Decoded.Verification := Unavailable_Verification;
      else
         Result := Make_Result
           (Incompatible_Contract, "unsupported native verification result", "qm.runner.qualified-verification");
      end if;
   end Check_Verification;
begin
   Value := (others => <>);
   Result := C.Validate (Expected);
   if Result.Kind /= Success then return; end if;
   if Response.Status.Kind not in Success | Negative_Result then Result := Response.Status; return; end if;
   Parse (To_String (Response.Document), Document, Result);
   if Result.Kind /= Success then return; end if;
   if Document.Kind (Document.Root) /= D.Object_Value or else Document.Length (Document.Root) /= 20 then
      raise Invalid_Outcome;
   elsif Document.As_Integer (Field (Document.Root, "schema_version", D.Integer_Value)) /= 1
     or else Text ("kind") /= "qualified-integration-outcome-v1"
   then
      Result := Make_Result
        (Incompatible_Contract, "unsupported qualified native outcome", "qm.runner.qualified-version");
      return;
   end if;
   Check_Outer_Bindings;
   declare
      Node : constant D.Node := Field (Document.Root, "native", D.Object_Value);
   begin
      if Document.As_Integer (Field (Node, "schema_version", D.Integer_Value)) /= 1
        or else Document.As_String (Field (Node, "kind", D.String_Value)) /= "work-operation"
      then raise Invalid_Outcome; end if;
      declare
         Diagnostics : constant D.Node := Field (Node, "diagnostics", D.Array_Value);
         pragma Unreferenced (Diagnostics);
      begin
         null;
      end;
      Native.Document := To_Unbounded_String (Jsonlib.Serializers.To_String (Document, Node));
   end;
   Decode_Snapshot (Native, Decoded.Snapshot, Result);
   if Result.Kind /= Success then return; end if;
   if not Native_Matches then raise Invalid_Outcome; end if;
   Check_Verification;
   if Result.Kind = Success then
      --  The native snapshot describes the current view, which has no active workspace after application.
      --  The outer immutable outcome independently binds the exact ended workspace already checked above.
      Decoded.Snapshot.Workspace_Id := Expected (C.Workspace);
      Decoded.Snapshot.Workspace_State := To_Unbounded_String ("integrated");
      Value := Decoded;
   end if;
exception
   when Invalid_Outcome | Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result
        (Integrity_Error, "qualified native outcome bindings disagree", "qm.runner.qualified-outcome");
end Decode_Qualified_Outcome;
