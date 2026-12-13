with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;

separate (Quality_Manager.Recovery_Contracts)
procedure Decode_Request (Payload : String; Value : out Binding; Result : out Operation_Result) is
   package D renames Jsonlib.Documents;
   use type D.Value_Kind;
   Document : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Decoded : Binding;
   Members : D.Node;

   function Field (Parent : D.Node; Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Document.Member (Parent, Name);
   begin
      if not D.Is_Present (Node) or else Document.Kind (Node) /= Kind then
         raise Constraint_Error with "missing or mistyped native recovery field";
      end if;
      return Node;
   end Field;
begin
   Value := [others => Null_Unbounded_String];
   Jsonlib.Parsers.Parse
     (Payload, Document, Error, (Max_Depth => 3, Max_Length => Maximum_Request_Bytes,
                                 Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
   if Jsonlib.Errors.Failed (Error) or else Document.Kind (Document.Root) /= D.Object_Value
     or else Document.Length (Document.Root) /= 4
   then
      Result := Make_Result (Integrity_Error, "invalid native recovery request", "qm.recovery.decode");
      return;
   elsif Document.As_Integer (Field (Document.Root, "schema_version", D.Integer_Value)) /= 1
     or else Document.As_String (Field (Document.Root, "kind", D.String_Value)) /= "qualified-recovery-request-v1"
   then
      Result := Make_Result (Incompatible_Contract, "unsupported native recovery request", "qm.recovery.version");
      return;
   end if;
   Members := Field (Document.Root, "binding", D.Object_Value);
   if Document.Length (Members) /= Binding_Field'Pos (Binding_Field'Last) + 1 then
      raise Constraint_Error with "incomplete or extended native recovery binding";
   end if;
   for Key in Binding_Field loop
      Decoded (Key) := To_Unbounded_String (Document.As_String (Field (Members, Field_Name (Key), D.String_Value)));
   end loop;
   Result := Validate (Decoded);
   if Result.Kind /= Success then return; end if;
   if Document.As_String (Field (Document.Root, "request_sha256", D.String_Value)) /= Request_Digest (Decoded) then
      Result := Make_Result (Integrity_Error, "native recovery request digest differs", "qm.recovery.request-digest");
      return;
   end if;
   Value := Decoded;
exception
   when Constraint_Error =>
      Value := [others => Null_Unbounded_String];
      Result := Make_Result
        (Integrity_Error, "invalid native recovery request values", "qm.recovery.decode-values");
end Decode_Request;
