with Interfaces;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;

separate (Quality_Manager.Integration_Contexts)
procedure Decode
  (Payload : String; Value : out Context; Result : out Quality_Manager.Results.Operation_Result;
   Historical : Boolean := False) is
   package D renames Jsonlib.Documents;
   use Quality_Manager.Results;
   use type D.Value_Kind;
   use type Interfaces.Unsigned_64;
   Document : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Decoded : Context;

   function Field (Parent : D.Node; Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Document.Member (Parent, Name);
   begin
      if not D.Is_Present (Node) or else Document.Kind (Node) /= Kind then
         raise Constraint_Error with "missing or mistyped retained integration context";
      end if;
      return Node;
   end Field;

   procedure Shape (Node : D.Node; Count : Natural) is
   begin
      if Document.Kind (Node) /= D.Object_Value or else Document.Length (Node) /= Count then
         raise Constraint_Error with "incomplete or extended retained integration context";
      end if;
   end Shape;

   function Text (Parent : D.Node; Name : String; Bound : Positive := 4_096) return Unbounded_String is
      Raw : constant String := Document.As_String (Field (Parent, Name, D.String_Value));
   begin
      if Raw'Length > Bound or else (for some Byte of Raw => Byte < ' ' or else Byte = ASCII.DEL) then
         raise Constraint_Error with "unbounded retained context text";
      end if;
      return To_Unbounded_String (Raw);
   end Text;

   function Inventory (Name : String) return R.Inventory is
      Node : constant D.Node := Field (Document.Root, Name, D.Object_Value);
      Files : constant D.Node := Field (Node, "files", D.Array_Value);
      Output : R.Inventory;
   begin
      Shape (Node, 4);
      if Document.As_Integer (Field (Node, "version", D.Integer_Value)) not in 1 .. 2
        or else Document.Length (Files) not in 1 .. R.Maximum_Files
      then raise Constraint_Error with "unsupported or incomplete retained inventory"; end if;
      Output.Version := Natural (Document.As_Integer (Field (Node, "version", D.Integer_Value)));
      Output.Source_Identity := Text (Node, "source");
      Output.Manifest_Digest := Text (Node, "manifest");
      for Index in 1 .. Document.Length (Files) loop
         declare
            Entry_Node : constant D.Node := Document.Element (Files, Index);
            Raw : constant String := To_String (Text (Entry_Node, "size"));
            Size : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Value (Raw);
            Kind : constant String := To_String (Text (Entry_Node, "kind"));
            Executable : constant Boolean := Document.As_Boolean (Field (Entry_Node, "executable", D.Boolean_Value));
            Bits : Natural := 0;
         begin
            Shape (Entry_Node, (if Output.Version = 2 then 6 else 5));
            if Output.Version = 2 then
               declare
                  Raw_Bits : constant Long_Long_Integer :=
                    Document.As_Integer (Field (Entry_Node, "executable_bits", D.Integer_Value));
               begin
                  if Raw_Bits not in 0 .. 8#111# then raise Constraint_Error; end if;
                  Bits := Natural (Raw_Bits);
                  if (Interfaces.Unsigned_64 (Bits) and not 8#111#) /= 0 or else Executable /= (Bits /= 0) then
                     raise Constraint_Error with "inconsistent retained executable bits";
                  end if;
               end;
            end if;
            if Ada.Strings.Fixed.Trim (Size'Image, Ada.Strings.Both) /= Raw
              or else Kind /= R.Regular_File'Image
            then raise Constraint_Error with "noncanonical retained file"; end if;
            Output.Files.Append
              (R.File_Entry'(Path => Text (Entry_Node, "path"), SHA256 => Text (Entry_Node, "sha256"), Size => Size,
                Executable => Executable, Kind => R.Regular_File, Executable_Bits => Bits));
         end;
      end loop;
      return Output;
   end Inventory;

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
     (Payload, Document, Error, (Max_Depth => 8, Max_Length => Maximum_Bytes,
                                 Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
   if Jsonlib.Errors.Failed (Error) then raise Constraint_Error; end if;
   Shape (Document.Root, 10);
   if Document.As_Integer (Field (Document.Root, "schema_version", D.Integer_Value)) /= 1
     or else To_String (Text (Document.Root, "kind")) /= "integration-context-v1"
   then
      Result := Make_Result
        (Incompatible_Contract, "unsupported retained integration context", "qm.integration.context");
      return;
   end if;
   Decoded.Work_Id := Text (Document.Root, "work_id", 1_024);
   if Length (Decoded.Work_Id) = 0 then raise Constraint_Error; end if;
   declare
      Request_Node : constant D.Node := Field (Document.Root, "native_request", D.Object_Value);
   begin
      Quality_Manager.Integration_Contracts.Decode_Request
        (Jsonlib.Serializers.To_String (Document, Request_Node), Decoded.Native, Result, Historical => Historical);
   end;
   if Result.Kind /= Success then return; end if;
   Decoded.Baseline := Inventory ("baseline");
   Decoded.Proposed := Inventory ("proposed");
   Decoded.Global_Policy := Policy ("global_policy");
   Decoded.Project_Policy := Policy ("project_policy");
   Decoded.Integration_Approval := Text (Document.Root, "integration_approval", 1_024);
   declare
      Grants : constant D.Node := Field (Document.Root, "grants", D.Object_Value);
   begin
      Shape (Grants, P.Action_Kind'Pos (P.Action_Kind'Last) + 1);
      for Action in P.Action_Kind loop
         Decoded.Grants (Action) := Text (Grants, Action'Image, 1_024);
      end loop;
   end;
   Value := Decoded;
   Result := Make_Result (Success);
exception
   when Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result
        (Integrity_Error, "malformed retained integration context", "qm.integration.context-values");
end Decode;
