with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;

package body Quality_Manager.Recovery_Contexts is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Results;
   package P renames Quality_Manager.Policies;
   use type P.Action_Kind;
   use type Jsonlib.Documents.Value_Kind;

   function Q (Raw : String) return String is ('"' & Jsonlib.Serializers.Escape (Raw) & '"');

   function Policy_JSON (Value : P.Policy_Set) return String is
      Output : Unbounded_String := To_Unbounded_String
        ("{""digest"":" & Q (To_String (Value.Digest)) & ",""permissions"":{");
   begin
      for Action in P.Action_Kind loop
         Append (Output, (if Action = P.Action_Kind'First then "" else ",")
                 & Q (Action'Image) & ':' & Q (Value.Permissions (Action)'Image));
      end loop;
      return To_String (Output) & "}}";
   end Policy_JSON;

   function Encode (Value : Context) return String is
      Output : constant String :=
        "{""schema_version"":1,""kind"":""recovery-context-v1"",""work_id"":" & Q (To_String (Value.Work_Id))
        & ",""recovery_approval"":" & Q (To_String (Value.Recovery_Approval))
        & ",""native_request"":" & Quality_Manager.Recovery_Contracts.Encode_Request (Value.Native)
        & ",""global_policy"":" & Policy_JSON (Value.Global_Policy)
        & ",""project_policy"":" & Policy_JSON (Value.Project_Policy) & '}';
   begin
      if Output'Length > Maximum_Bytes then
         raise Constraint_Error with "complete recovery context exceeds bound";
      end if;
      return Output;
   end Encode;

   procedure Decode (Payload : String; Value : out Context; Result : out Operation_Result) is separate;
end Quality_Manager.Recovery_Contexts;
