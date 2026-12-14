with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;

separate (Quality_Manager.Integration_Contracts)
procedure Decode_Request
  (Payload : String; Value : out Binding; Result : out Operation_Result; Historical : Boolean := False) is
   package D renames Jsonlib.Documents;
   use type D.Value_Kind;
   Document : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Decoded : Binding;
   Members : D.Node;
   Version : Long_Long_Integer;

   function Field (Parent : D.Node; Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Document.Member (Parent, Name);
   begin
      if not D.Is_Present (Node) or else Document.Kind (Node) /= Kind then
         raise Constraint_Error with "missing or mistyped native integration field";
      end if;
      return Node;
   end Field;

   function Version_Supported return Boolean is
     ((Version = 2 or else (Historical and then Version = 1))
      and then Document.As_String (Field (Document.Root, "kind", D.String_Value)) =
        (if Version = 2 then "qualified-integration-request-v2" else "qualified-integration-request-v1"));
begin
   Value := [others => Null_Unbounded_String];
   Jsonlib.Parsers.Parse
     (Payload, Document, Error, (Max_Depth => 3, Max_Length => 98_304,
                                 Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
   if Jsonlib.Errors.Failed (Error) or else Document.Kind (Document.Root) /= D.Object_Value
     or else Document.Length (Document.Root) /= 4
   then
      Result := Make_Result (Integrity_Error, "invalid native authority request", "qm.integration.decode");
      return;
   end if;
   Version := Document.As_Integer (Field (Document.Root, "schema_version", D.Integer_Value));
   if not Version_Supported then
      Result := Make_Result (Incompatible_Contract, "unsupported native authority request", "qm.integration.version");
      return;
   end if;
   Members := Field (Document.Root, "binding", D.Object_Value);
   if Document.Length (Members) /= (if Version = 1 then 21 else 22) then
      raise Constraint_Error with "incomplete or extended native binding";
   end if;
   for Key in Binding_Field loop
      if Key /= Original_Source_SHA256 or else Version = 2 then
         Decoded (Key) := To_Unbounded_String (Document.As_String (Field (Members, Field_Name (Key), D.String_Value)));
      end if;
   end loop;
   Result := Validate (Decoded, Historical => Version = 1 and then Historical);
   if Result.Kind /= Success then return; end if;
   if Document.As_String (Field (Document.Root, "request_sha256", D.String_Value)) /= Request_Digest (Decoded) then
      Result := Make_Result (Integrity_Error, "native request digest differs", "qm.integration.request-digest");
      return;
   end if;
   Value := Decoded;
exception
   when Constraint_Error =>
      Value := [others => Null_Unbounded_String];
      Result := Make_Result
        (Integrity_Error, "invalid native authority request values", "qm.integration.decode-values");
end Decode_Request;
