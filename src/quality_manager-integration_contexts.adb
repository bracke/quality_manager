with Ada.Strings.Fixed;
with Jsonlib.Serializers;

package body Quality_Manager.Integration_Contexts is
   use Ada.Strings.Unbounded;
   package P renames Quality_Manager.Policies;
   package R renames Quality_Manager.Protection;
   use type P.Action_Kind;

   function Q (Value : String) return String is ('"' & Jsonlib.Serializers.Escape (Value) & '"');

   function Inventory_JSON (Value : R.Inventory) return String is
      Output : Unbounded_String := To_Unbounded_String
        ("{""version"":" & Ada.Strings.Fixed.Trim (Value.Version'Image, Ada.Strings.Both)
         & ",""source"":" & Q (To_String (Value.Source_Identity))
         & ",""manifest"":" & Q (To_String (Value.Manifest_Digest)) & ",""files"":[");
      First : Boolean := True;
   begin
      for Entry_Data of Value.Files loop
         Append (Output, (if First then "" else ",") & "{""path"":" & Q (To_String (Entry_Data.Path))
                 & ",""sha256"":" & Q (To_String (Entry_Data.SHA256))
                 & ",""size"":" & Q (Ada.Strings.Fixed.Trim (Entry_Data.Size'Image, Ada.Strings.Both))
                 & ",""executable"":" & (if Entry_Data.Executable then "true" else "false")
                 & (if Value.Version = 2 or else Entry_Data.Executable_Bits /= 0 then
                       ",""executable_bits"":"
                       & Ada.Strings.Fixed.Trim (Entry_Data.Executable_Bits'Image, Ada.Strings.Both)
                    else "")
                 & ",""kind"":" & Q (Entry_Data.Kind'Image) & "}");
         First := False;
      end loop;
      return To_String (Output) & "]}";
   end Inventory_JSON;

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
      Output : Unbounded_String := To_Unbounded_String
        ("{""schema_version"":1,""kind"":""integration-context-v1"",""work_id"":" & Q (To_String (Value.Work_Id))
         & ",""native_request"":" & Quality_Manager.Integration_Contracts.Encode_Request (Value.Native)
         & ",""baseline"":" & Inventory_JSON (Value.Baseline)
         & ",""proposed"":" & Inventory_JSON (Value.Proposed)
         & ",""global_policy"":" & Policy_JSON (Value.Global_Policy)
         & ",""project_policy"":" & Policy_JSON (Value.Project_Policy) & ",""grants"":{");
   begin
      for Action in P.Action_Kind loop
         Append (Output, (if Action = P.Action_Kind'First then "" else ",")
                 & Q (Action'Image) & ':' & Q (To_String (Value.Grants (Action))));
      end loop;
      return To_String (Output) & "},""integration_approval"":" & Q (To_String (Value.Integration_Approval)) & "}";
   end Encode;

   procedure Decode
     (Payload : String; Value : out Context; Result : out Quality_Manager.Results.Operation_Result;
      Historical : Boolean := False) is separate;
end Quality_Manager.Integration_Contexts;
