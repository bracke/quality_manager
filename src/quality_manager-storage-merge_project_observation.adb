with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;

separate (Quality_Manager.Storage)
procedure Merge_Project_Observation
  (Existing : Stored_Entity; Updated : in out Stored_Entity; Result : out Operation_Result) is
   package D renames Jsonlib.Documents;
   use type D.Value_Kind;
   Current, Incoming : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   function Read (Payload : String; Doc : in out D.Document) return Boolean is
   begin
      Jsonlib.Parsers.Parse
        (Payload, Doc, Error,
         (Max_Depth => 16, Max_Length => 1_048_576, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      return not Jsonlib.Errors.Failed (Error) and then Doc.Kind (Doc.Root) = D.Object_Value
        and then D.Is_Present (Doc.Member (Doc.Root, "project"))
        and then Doc.Kind (Doc.Member (Doc.Root, "project")) = D.Object_Value;
   end Read;
begin
   Result := Make_Result
     (Integrity_Error, "project observation cannot replace inconsistent project metadata",
      "qm.storage.project-metadata");
   if Existing.Kind /= Project_Record or else Updated.Kind /= Project_Record
     or else not Read (To_String (Existing.Payload), Current)
     or else not Read (To_String (Updated.Payload), Incoming)
   then
      return;
   end if;
   if Jsonlib.Serializers.To_String
        (Current, Current.Member (Current.Root, "project"),
         (Sort_Members => True, others => <>)) /=
      Jsonlib.Serializers.To_String
        (Incoming, Incoming.Member (Incoming.Root, "project"),
         (Sort_Members => True, others => <>))
     or else Incoming.Length (Incoming.Root) /= 3
     or else Incoming.Kind (Incoming.Member (Incoming.Root, "last_assessment_run")) /= D.Integer_Value
     or else Incoming.Kind (Incoming.Member (Incoming.Root, "last_source_fingerprint")) /= D.String_Value
   then
      return;
   end if;
   Current.Set_Member
     (Current.Root, "last_assessment_run",
      Current.Copy (Incoming, Incoming.Member (Incoming.Root, "last_assessment_run")));
   Current.Set_Member
     (Current.Root, "last_source_fingerprint",
      Current.Copy (Incoming, Incoming.Member (Incoming.Root, "last_source_fingerprint")));
   Updated.Payload := To_Unbounded_String (Jsonlib.Serializers.To_String (Current));
   Result := Validate_Entity (Updated);
end Merge_Project_Observation;
