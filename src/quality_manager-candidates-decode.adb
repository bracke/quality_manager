with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;

separate (Quality_Manager.Candidates)
procedure Decode (Payload : String; Value : out Evidence; Result : out Operation_Result) is
   package D renames Jsonlib.Documents;
   use type D.Value_Kind;
   Document : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Decoded : Evidence;

   function Field (Name : String; Kind : D.Value_Kind) return D.Node is
      Node : constant D.Node := Document.Member (Document.Root, Name);
   begin
      if not D.Is_Present (Node) or else Document.Kind (Node) /= Kind then
         raise Constraint_Error with "missing or mistyped candidate reference field";
      end if;
      return Node;
   end Field;

   function Read_Text (Name : String) return Text is
      Image : constant String := Document.As_String (Field (Name, D.String_Value));
   begin
      if Image'Length > 1_024 or else (for some Byte of Image => Byte < ' ' or else Byte = ASCII.DEL) then
         raise Constraint_Error with "invalid candidate reference text";
      end if;
      return To_Unbounded_String (Image);
   end Read_Text;
begin
   Value := (others => <>);
   Jsonlib.Parsers.Parse
     (Payload, Document, Error, (Max_Depth => 2, Max_Length => 16_384,
                                 Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
   if Jsonlib.Errors.Failed (Error) or else Document.Kind (Document.Root) /= D.Object_Value
     or else Document.Length (Document.Root) /= 23
   then
      Result := Make_Result (Integrity_Error, "invalid candidate reference document", "qm.candidate.decode");
      return;
   elsif Document.As_Integer (Field ("version", D.Integer_Value)) /= 1 then
      Result := Make_Result (Incompatible_Contract, "unsupported candidate reference contract", "qm.candidate.version");
      return;
   end if;
   Decoded.Work_Id := Read_Text ("work_id");
   Decoded.Work_Digest := Read_Text ("work_digest");
   Decoded.Native.Project_Id := Read_Text ("native_project");
   Decoded.Native.Task_Id := Read_Text ("native_task");
   Decoded.Native.Task_Revision := Read_Text ("native_revision");
   Decoded.Native.Operation_Id := Read_Text ("native_operation");
   Decoded.Native.Source_Fingerprint := Read_Text ("native_source");
   Decoded.Native.Execution_Policy := Read_Text ("native_policy");
   declare
      Image : constant String := To_String (Read_Text ("native_generation"));
   begin
      Decoded.Native.Generation := Interfaces.Unsigned_64'Value (Image);
      if Ada.Strings.Fixed.Trim (Decoded.Native.Generation'Image, Ada.Strings.Both) /= Image then
         raise Constraint_Error with "noncanonical native generation";
      end if;
   end;
   Decoded.Native.Workspace_Id := Read_Text ("native_workspace");
   Decoded.Native.Invocation_Id := Read_Text ("native_invocation");
   Decoded.Candidate_Id := Read_Text ("candidate_id");
   Decoded.Manifest_Digest := Read_Text ("manifest");
   Decoded.Request_Digest := Read_Text ("request");
   Decoded.Candidate_Source := Read_Text ("candidate_source");
   declare
      Run : constant Long_Long_Integer := Document.As_Integer (Field ("assessment_run", D.Integer_Value));
   begin
      if Run not in 0 .. Long_Long_Integer (Natural'Last) then raise Constraint_Error; end if;
      Decoded.Assessment_Run := Natural (Run);
   end;
   Decoded.Preliminary_Report := Read_Text ("preliminary");
   Decoded.Target_Satisfied := Document.As_Boolean (Field ("target_satisfied", D.Boolean_Value));
   Decoded.Qualification_Digest := Read_Text ("qualification");
   Decoded.Integration_Operation := Read_Text ("integration");
   Decoded.Integrated_Native_Source := Read_Text ("integrated_native_source");
   Decoded.Final_Verification := Read_Text ("final_verification");
   Result := Validate (Decoded, Awaiting_Candidate);
   if Result.Kind = Success then Value := Decoded; end if;
exception
   when Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result (Integrity_Error, "invalid candidate reference values", "qm.candidate.decode-values");
end Decode;
