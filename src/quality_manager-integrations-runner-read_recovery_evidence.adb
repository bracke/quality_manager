separate (Quality_Manager.Integrations.Runner)
procedure Read_Recovery_Evidence
  (Item : Adapter; Original : Quality_Manager.Integration_Contracts.Binding;
   Value : out Recovery_Evidence; Result : out Operation_Result) is
   package C renames Quality_Manager.Integration_Contracts;
   package D renames Jsonlib.Documents;
   Args : Processes.String_Vectors.Vector;
   Response : JSON_CLI.Response;
   Document : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Decoded : Recovery_Evidence;

   function Field (Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Document.Member (Document.Root, Name);
   begin
      if not D.Is_Present (Node) or else Document.Kind (Node) /= Kind then raise Constraint_Error; end if;
      return Node;
   end Field;

   function Text (Name : String) return Unbounded_String is
      Raw : constant String := Document.As_String (Field (Name, D.String_Value));
   begin
      if Raw'Length not in 1 .. 4_096 or else (for some Byte of Raw => Byte < ' ' or else Byte = ASCII.DEL) then
         raise Constraint_Error;
      end if;
      return To_Unbounded_String (Raw);
   end Text;

   function SHA256 (Raw : Unbounded_String) return Boolean is
     (Length (Raw) = 64 and then (for all Byte of To_String (Raw) => Byte in '0' .. '9' | 'a' .. 'f'));
begin
   Value := (others => <>);
   Result := C.Validate (Original, Historical => True);
   if Result.Kind /= Success then return; end if;
   if Length (Item.Evidence_Executable) = 0 then
      Result := Make_Result
        (Not_Ready, "native SDK evidence adapter is not configured", "qm.recovery.evidence-adapter");
      return;
   end if;
   Args.Append (To_Unbounded_String ("--project"));
   Args.Append (Original (C.Project_Directory));
   Args.Append (To_Unbounded_String ("--integration-operation"));
   Args.Append (Original (C.Integration_Operation));
   Args.Append (To_Unbounded_String ("--format"));
   Args.Append (To_Unbounded_String ("json"));
   JSON_CLI.Execute
     (Executable => To_String (Item.Evidence_Executable), Arguments => Args,
      Working_Directory => To_String (Item.Working_Directory), Environment => Item.Environment,
      Contract => JSON_CLI.Model_Runner_Contract, Schema_Version => 1, Timeout_Seconds => 60, Output_Limit => 524_288,
      Result => Response, Discriminator_Name => "kind", Discriminator_Value => "native-recovery-evidence-v1");
   Result := Response.Status;
   if Result.Kind /= Success then return; end if;
   Jsonlib.Parsers.Parse
     (To_String (Response.Document), Document, Error,
      (Max_Depth => 2, Max_Length => 524_288, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
   if Jsonlib.Errors.Failed (Error) or else Document.Kind (Document.Root) /= D.Object_Value
     or else Document.Length (Document.Root) /= 8
   then raise Constraint_Error; end if;
   if Document.As_Integer (Field ("schema_version", D.Integer_Value)) /= 1
     or else To_String (Text ("kind")) /= "native-recovery-evidence-v1"
   then
      Result := Make_Result (Incompatible_Contract, "unsupported native SDK evidence", "qm.recovery.evidence-version");
      return;
   end if;
   if Text ("integration_operation") /= Original (C.Integration_Operation)
     or else Document.As_String (Field ("integration_request", D.String_Value)) /= C.Canonical_Binding (Original)
   then raise Constraint_Error; end if;
   Decoded.Preimage_SHA256 := Text ("preimage_sha256");
   Decoded.Configuration := Text ("configuration");
   Decoded.Issuer := Text ("issuer");
   Decoded.Verifier_SHA256 := Text ("verifier_sha256");
   if not SHA256 (Decoded.Preimage_SHA256) or else not SHA256 (Decoded.Verifier_SHA256) then
      raise Constraint_Error;
   end if;
   Value := Decoded;
exception
   when Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result
        (Integrity_Error, "native SDK evidence is incomplete or substituted", "qm.recovery.evidence");
end Read_Recovery_Evidence;
