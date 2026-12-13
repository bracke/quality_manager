separate (Quality_Manager.Storage.Decoding)
procedure Decode_Verification
  (Stored : Stored_Entity; Value : out Quality_Manager.Storage.Schema.Verification;
   Result : out Operation_Result) is
   package D renames Jsonlib.Documents;
   Prefix : constant String := "verification:";
   Key : constant String := To_String (Stored.Entity_Key);
   Document : D.Document;
   Decoded : Quality_Manager.Storage.Schema.Verification;
   Run : Natural;

   function Read_Text (Name : String) return Unbounded_String is
      Text : Unbounded_String;
   begin
      if not String_Field (Document, Document.Root, Name, Text) or else Length (Text) not in 1 .. 4_096
        or else (for some Byte of To_String (Text) => Byte < ' ' or else Byte = ASCII.DEL)
      then raise Constraint_Error; end if;
      return Text;
   end Read_Text;
begin
   Value := (Assessment => (Project => (Null_Unbounded_String, 1, Null_Unbounded_String), Run_Id => 1), others => <>);
   if Stored.Kind /= Verification_Record or else not Stored.Terminal or else Stored.Generation /= 1
     or else To_String (Stored.State) /= "RECORDED" or else Key'Length <= Prefix'Length
     or else Key (Key'First .. Key'First + Prefix'Length - 1) /= Prefix
   then raise Constraint_Error; end if;
   Parse (To_String (Stored.Payload), Document, Result);
   if Result.Kind /= Success then return; end if;
   if Document.Kind (Document.Root) /= D.Object_Value or else Document.Length (Document.Root) /= 11
     or else not Natural_Field (Document, Document.Root, "assessment_run", Run) or else Run = 0
     or else not Project_Field (Document, Document.Root, Decoded.Assessment.Project, "assessment_project")
   then raise Constraint_Error; end if;
   Decoded.Composite_Key := To_Unbounded_String (Key (Key'First + Prefix'Length .. Key'Last));
   Decoded.Work_Id := Read_Text ("work_id");
   Decoded.Assessment.Run_Id := Positive (Run);
   Decoded.Contract_Digest := Read_Text ("contract_digest");
   Decoded.Native_Result := Read_Text ("native_result");
   Decoded.Improve_Result := Read_Text ("improve_result");
   Decoded.Regression_Result := Read_Text ("regression_result");
   Decoded.Candidate_Revision := Read_Text ("candidate_revision");
   Decoded.Source_Fingerprint := Read_Text ("source_fingerprint");
   Decoded.Policy_Fingerprint := Read_Text ("policy_fingerprint");
   Decoded.Toolchain_Fingerprint := Read_Text ("toolchain_fingerprint");
   Value := Decoded;
exception
   when Constraint_Error =>
      Result := Make_Result (Integrity_Error, "independent verification row is incomplete", "qm.recovery.verification");
end Decode_Verification;
