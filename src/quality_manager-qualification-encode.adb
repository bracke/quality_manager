with Ada.Strings.Fixed;
with Jsonlib.Serializers;

separate (Quality_Manager.Qualification)
function Encode (Value : Request) return String is
   function Q (Image : String) return String is ('"' & Jsonlib.Serializers.Escape (Image) & '"');
   function N (Number : Natural) return String is (Ada.Strings.Fixed.Trim (Number'Image, Ada.Strings.Both));
   function U (Number : Interfaces.Unsigned_64) return String is
     (Q (Ada.Strings.Fixed.Trim (Number'Image, Ada.Strings.Both)));
   function Encoded_Witness (Item : Witness) return String is
     ("{""version"":" & N (Item.Version)
      & ",""producer"":" & Q (Item.Producer'Image) & ",""state"":" & Q (Item.State'Image)
      & ",""subject"":" & Q (To_String (Item.Subject_Digest))
      & ",""policy"":" & Q (To_String (Item.Policy_Digest))
      & ",""evidence_id"":" & Q (To_String (Item.Evidence_Id))
      & ",""evidence_digest"":" & Q (To_String (Item.Evidence_Digest))
      & ",""observed_at"":" & U (Item.Observed_At) & ",""valid_until"":" & U (Item.Valid_Until) & "}");
   Gates : Text := To_Unbounded_String ("{");
begin
   for Gate in Gate_Kind loop
      if Gate /= Gate_Kind'First then Append (Gates, ","); end if;
      Append (Gates, Q (Gate'Image) & ':' & Encoded_Witness (Value.Gates (Gate)));
   end loop;
   Append (Gates, "}");
   return "{""schema_version"":" & N (Value.Version) & ",""contract"":""candidate-qualification-v1"""
     & ",""candidate"":" & Quality_Manager.Candidates.Encode (Value.Candidate)
     & ",""policy_sha256"":" & Q (To_String (Value.Policy_Digest))
     & ",""lease_resource"":" & Q (To_String (Value.Lease_Resource))
     & ",""lease_owner"":" & Q (To_String (Value.Lease_Owner))
     & ",""lease_generation"":" & U (Value.Lease_Generation)
     & ",""checked_at"":" & U (Value.Checked_At) & ",""valid_until"":" & U (Value.Valid_Until)
     & ",""gates"":" & To_String (Gates) & "}";
end Encode;
