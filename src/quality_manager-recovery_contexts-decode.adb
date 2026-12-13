separate (Quality_Manager.Recovery_Contexts)
procedure Decode (Payload : String; Value : out Context; Result : out Operation_Result) is
   package D renames Jsonlib.Documents;
   Document : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Decoded : Context;

   function Field (Parent : D.Node; Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Document.Member (Parent, Name);
   begin
      if not D.Is_Present (Node) or else Document.Kind (Node) /= Kind then raise Constraint_Error; end if;
      return Node;
   end Field;

   procedure Shape (Node : D.Node; Count : Natural) is
   begin
      if Document.Kind (Node) /= D.Object_Value or else Document.Length (Node) /= Count then
         raise Constraint_Error;
      end if;
   end Shape;

   function Text (Parent : D.Node; Name : String; Bound : Positive := 4_096) return Unbounded_String is
      Raw : constant String := Document.As_String (Field (Parent, Name, D.String_Value));
   begin
      if Raw'Length not in 1 .. Bound or else (for some Byte of Raw => Byte < ' ' or else Byte = ASCII.DEL) then
         raise Constraint_Error;
      end if;
      return To_Unbounded_String (Raw);
   end Text;

   function Policy (Name : String) return P.Policy_Set is
      Node : constant D.Node := Field (Document.Root, Name, D.Object_Value);
      Map : constant D.Node := Field (Node, "permissions", D.Object_Value);
      Output : P.Policy_Set;
   begin
      Shape (Node, 2);
      Shape (Map, P.Action_Kind'Pos (P.Action_Kind'Last) + 1);
      Output.Digest := Text (Node, "digest");
      for Action in P.Action_Kind loop
         declare
            Raw : constant String := To_String (Text (Map, Action'Image));
         begin
            Output.Permissions (Action) := P.Permission'Value (Raw);
            if Output.Permissions (Action)'Image /= Raw then raise Constraint_Error; end if;
         end;
      end loop;
      return Output;
   end Policy;
begin
   Value := (others => <>);
   Jsonlib.Parsers.Parse
     (Payload, Document, Error, (Max_Depth => 6, Max_Length => Maximum_Bytes,
                                 Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
   if Jsonlib.Errors.Failed (Error) then raise Constraint_Error; end if;
   Shape (Document.Root, 7);
   if Document.As_Integer (Field (Document.Root, "schema_version", D.Integer_Value)) /= 1
     or else To_String (Text (Document.Root, "kind")) /= "recovery-context-v1"
   then
      Result := Make_Result
        (Incompatible_Contract, "unsupported retained recovery context", "qm.recovery.context-version");
      return;
   end if;
   Decoded.Work_Id := Text (Document.Root, "work_id", 1_024);
   Decoded.Recovery_Approval := Text (Document.Root, "recovery_approval", 256);
   Quality_Manager.Recovery_Contracts.Decode_Request
     (Jsonlib.Serializers.To_String (Document, Field (Document.Root, "native_request", D.Object_Value)),
      Decoded.Native, Result);
   if Result.Kind /= Success then return; end if;
   Decoded.Global_Policy := Policy ("global_policy");
   Decoded.Project_Policy := Policy ("project_policy");
   Value := Decoded;
exception
   when Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result (Integrity_Error, "incomplete retained recovery context", "qm.recovery.context-values");
end Decode;
