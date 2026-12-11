with Ada.Strings.Fixed;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;

separate (Quality_Manager.Qualification)
procedure Decode (Payload : String; Value : out Request; Result : out Operation_Result) is
   package D renames Jsonlib.Documents;
   use type D.Value_Kind;
   Document : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Decoded : Request;
   Unsupported_Value : exception;

   function Field (Parent : D.Node; Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Document.Member (Parent, Name);
   begin
      if not D.Is_Present (Node) or else Document.Kind (Node) /= Kind then raise Constraint_Error; end if;
      return Node;
   end Field;

   function Read_Text (Parent : D.Node; Name : String) return Text is
      Image : constant String := Document.As_String (Field (Parent, Name, D.String_Value));
   begin
      if Image'Length > 1_024 or else (for some Byte of Image => Byte < ' ' or else Byte = ASCII.DEL) then
         raise Constraint_Error;
      end if;
      return To_Unbounded_String (Image);
   end Read_Text;

   function Read_Sequence (Parent : D.Node; Name : String) return Interfaces.Unsigned_64 is
      Image : constant String := To_String (Read_Text (Parent, Name));
      Number : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Value (Image);
   begin
      if Ada.Strings.Fixed.Trim (Number'Image, Ada.Strings.Both) /= Image then raise Constraint_Error; end if;
      return Number;
   end Read_Sequence;

   procedure Check_Version (Parent : D.Node; Name : String) is
   begin
      if Document.As_Integer (Field (Parent, Name, D.Integer_Value)) /= 1 then raise Unsupported_Value; end if;
   end Check_Version;

   function Read_Producer (Parent : D.Node) return Producer_Kind is
      Image : constant String := To_String (Read_Text (Parent, "producer"));
   begin
      for Producer in Producer_Kind loop
         if Image = Producer'Image then return Producer; end if;
      end loop;
      raise Unsupported_Value;
   end Read_Producer;

   function Read_State (Parent : D.Node) return Gate_State is
      Image : constant String := To_String (Read_Text (Parent, "state"));
   begin
      for State in Gate_State loop
         if Image = State'Image then return State; end if;
      end loop;
      raise Unsupported_Value;
   end Read_State;

   function Read_Witness (Parent : D.Node) return Witness is
      Item : Witness;
   begin
      if Document.Length (Parent) /= 9 then raise Constraint_Error; end if;
      Check_Version (Parent, "version");
      Item.Producer := Read_Producer (Parent);
      Item.State := Read_State (Parent);
      Item.Subject_Digest := Read_Text (Parent, "subject");
      Item.Policy_Digest := Read_Text (Parent, "policy");
      Item.Evidence_Id := Read_Text (Parent, "evidence_id");
      Item.Evidence_Digest := Read_Text (Parent, "evidence_digest");
      Item.Observed_At := Read_Sequence (Parent, "observed_at");
      Item.Valid_Until := Read_Sequence (Parent, "valid_until");
      return Item;
   end Read_Witness;
begin
   Value := (others => <>);
   Jsonlib.Parsers.Parse
     (Payload, Document, Error, (Max_Depth => 8, Max_Length => 65_536,
                                 Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
   if Jsonlib.Errors.Failed (Error) or else Document.Kind (Document.Root) /= D.Object_Value
     or else Document.Length (Document.Root) /= 10
   then
      Result := Make_Result (Integrity_Error, "incomplete qualification envelope", "qm.qualification.decode");
      return;
   end if;
   Check_Version (Document.Root, "schema_version");
   if To_String (Read_Text (Document.Root, "contract")) /= "candidate-qualification-v1" then
      raise Unsupported_Value;
   end if;
   Quality_Manager.Candidates.Decode
     (Jsonlib.Serializers.To_String (Document, Field (Document.Root, "candidate", D.Object_Value)),
      Decoded.Candidate, Result);
   if Result.Kind /= Success then return; end if;
   Decoded.Policy_Digest := Read_Text (Document.Root, "policy_sha256");
   Decoded.Lease_Resource := Read_Text (Document.Root, "lease_resource");
   Decoded.Lease_Owner := Read_Text (Document.Root, "lease_owner");
   Decoded.Lease_Generation := Read_Sequence (Document.Root, "lease_generation");
   Decoded.Checked_At := Read_Sequence (Document.Root, "checked_at");
   Decoded.Valid_Until := Read_Sequence (Document.Root, "valid_until");
   declare
      Gates : constant D.Node := Field (Document.Root, "gates", D.Object_Value);
   begin
      if Document.Length (Gates) /= Gate_Kind'Pos (Gate_Kind'Last) + 1 then raise Constraint_Error; end if;
      for Gate in Gate_Kind loop
         Decoded.Gates (Gate) := Read_Witness (Field (Gates, Gate'Image, D.Object_Value));
      end loop;
   end;
   Value := Decoded;
   Result := Make_Result (Success);
exception
   when Unsupported_Value =>
      Result := Make_Result
        (Incompatible_Contract, "unsupported qualification contract or state", "qm.qualification.codec");
   when Constraint_Error =>
      Result := Make_Result
        (Integrity_Error, "malformed qualification evidence values", "qm.qualification.codec-values");
end Decode;
