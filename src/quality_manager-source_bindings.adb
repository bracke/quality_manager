with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Jsonlib.Errors;
with Quality_Manager.Identities;
with Jsonlib.Parsers;
with Jsonlib.Serializers;

package body Quality_Manager.Source_Bindings is
   use Quality_Manager.Results;
   use type Jsonlib.Documents.Value_Kind;

   procedure Read
     (Document : Jsonlib.Documents.Document;
      Node : Jsonlib.Documents.Node;
      Value : out Binding;
      Result : out Operation_Result) is
      Complete : Boolean := True;
      Actual_Contract : Text;
      procedure Field (Name : String; Target : out Text) is
         Item : constant Jsonlib.Documents.Node := Document.Member (Node, Name);
      begin
         Target := Null_Unbounded_String;
         if not Jsonlib.Documents.Is_Present (Item) or else
           Document.Kind (Item) /= Jsonlib.Documents.String_Value
         then
            Complete := False;
            return;
         end if;
         Target := To_Unbounded_String (Document.As_String (Item));
         if Length (Target) not in 1 .. 256 or else
           (for some Byte of To_String (Target) => Byte < ' ' or else Byte = ASCII.DEL)
         then
            Complete := False;
         end if;
      end Field;
   begin
      Value := (others => Null_Unbounded_String);
      Result := Make_Result
        (Incompatible_Contract, "owner source binding is incomplete or unsupported", "qm.sources.contract");
      if not Jsonlib.Documents.Is_Present (Node) or else
        Document.Kind (Node) /= Jsonlib.Documents.Object_Value or else Document.Length (Node) /= 6
      then
         return;
      end if;
      Field ("contract", Actual_Contract);
      Field ("assessment_source", Value.Assessment_Source);
      Field ("working_source", Value.Working_Source);
      Field ("native_source", Value.Native_Source);
      Field ("native_project", Value.Native_Project);
      Field ("native_policy", Value.Native_Policy);
      if Complete and then To_String (Actual_Contract) = Contract then
         Result := Make_Result (Success);
      else
         Value := (others => Null_Unbounded_String);
      end if;
   end Read;

   procedure Decode (Payload : String; Value : out Binding; Result : out Operation_Result) is
      Document : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
   begin
      Value := (others => Null_Unbounded_String);
      if Payload = "" then
         Result := Make_Result
           (Stale_Evidence, "work has no independently bound native source", "qm.sources.missing");
         return;
      end if;
      Jsonlib.Parsers.Parse
        (Payload, Document, Error,
         (Max_Depth => 2, Max_Length => 4_096, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      if Jsonlib.Errors.Failed (Error) then
         Result := Make_Result
           (Integrity_Error, "retained owner source binding is malformed", "qm.sources.json");
         return;
      end if;
      Read (Document, Document.Root, Value, Result);
   end Decode;

   procedure Check_Native
     (Value : Binding;
      Assessment_Source, Native_Source, Native_Project, Native_Policy : String;
      Result : out Operation_Result) is
   begin
      if Native_Source = "" or else Native_Project = "" or else Native_Policy = "" then
         Result := Make_Result
           (Incompatible_Contract, "native inspection lacks owner identities", "qm.sources.native-missing");
      elsif To_String (Value.Assessment_Source) /= Assessment_Source then
         Result := Make_Result
           (Integrity_Error, "owner binding belongs to another AQ baseline", "qm.sources.assessment");
      elsif To_String (Value.Native_Project) /= Native_Project then
         Result := Make_Result
           (Integrity_Error, "native project was replaced after planning", "qm.sources.native-project");
      elsif To_String (Value.Native_Source) /= Native_Source then
         Result := Make_Result
           (Stale_Evidence, "native source changed after planning", "qm.sources.native-source");
      elsif To_String (Value.Native_Policy) /= Native_Policy then
         Result := Make_Result
           (Stale_Evidence, "native execution policy changed after planning", "qm.sources.native-policy");
      else
         Result := Make_Result (Success);
      end if;
   end Check_Native;

   function Retained (Value : Binding; Findings : String) return String is
     ("{""binding"":" & Encode (Value) & ",""findings"":""" & Jsonlib.Serializers.Escape (Findings) & """}");

   procedure Read_Retained
     (Payload : String; Value : out Binding; Findings : out Text; Result : out Operation_Result) is
      Document : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
      Node : Jsonlib.Documents.Node;
   begin
      Value := (others => Null_Unbounded_String);
      Findings := Null_Unbounded_String;
      Jsonlib.Parsers.Parse
        (Payload, Document, Error,
         (Max_Depth => 3, Max_Length => 16_384, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Result := Make_Result (Integrity_Error, "retained work evidence is malformed", "qm.sources.evidence");
      if Jsonlib.Errors.Failed (Error) or else Document.Kind (Document.Root) /= Jsonlib.Documents.Object_Value
        or else Document.Length (Document.Root) /= 2
      then return; end if;
      Node := Document.Member (Document.Root, "findings");
      if not Jsonlib.Documents.Is_Present (Node) or else
        Document.Kind (Node) /= Jsonlib.Documents.String_Value
      then return; end if;
      Findings := To_Unbounded_String (Document.As_String (Node));
      Read (Document, Document.Member (Document.Root, "binding"), Value, Result);
      if Result.Kind /= Success then Findings := Null_Unbounded_String; end if;
   end Read_Retained;

   function Reference (Payload : String) return String is
     (Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (Contract),
          Quality_Manager.Identities.Text_Value (Payload)]));

   function Encode (Value : Binding) return String is
      function Q (Item : String) return String is ('"' & Jsonlib.Serializers.Escape (Item) & '"');
   begin
      return "{""contract"":" & Q (Contract)
        & ",""assessment_source"":" & Q (To_String (Value.Assessment_Source))
        & ",""working_source"":" & Q (To_String (Value.Working_Source))
        & ",""native_source"":" & Q (To_String (Value.Native_Source))
        & ",""native_project"":" & Q (To_String (Value.Native_Project))
        & ",""native_policy"":" & Q (To_String (Value.Native_Policy)) & "}";
   end Encode;
end Quality_Manager.Source_Bindings;
