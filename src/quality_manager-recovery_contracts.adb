with Ada.Characters.Handling;
with Ada.Streams;
with Ada.Strings.Fixed;
with GNAT.SHA256;
with Jsonlib.Serializers;

package body Quality_Manager.Recovery_Contracts is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;
   package C renames Quality_Manager.Integration_Contracts;

   function Field_Name (Field : Binding_Field) return String is
     (if Field = Task_Id then "task" else Ada.Characters.Handling.To_Lower (Field'Image));

   function Image (Value : Interfaces.Unsigned_64) return String is
     (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Both));

   function Quoted (Value : String) return String is ('"' & Jsonlib.Serializers.Escape (Value) & '"');

   function Is_SHA256 (Value : String) return Boolean is
     (Value'Length = 64 and then (for all Byte of Value => Byte in '0' .. '9' | 'a' .. 'f'));

   function Is_Operation (Value : String) return Boolean is
     (Value'Length in 1 .. 128 and then
        (for all Byte of Value => Byte in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '_' | '.'));

   function Is_Number (Value : String) return Boolean is
      Number : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Value (Value);
   begin
      return Number > 0 and then Image (Number) = Value;
   exception
      when Constraint_Error => return False;
   end Is_Number;

   function Is_Path (Value : String) return Boolean is
      Start : Positive := Value'First + 1;
   begin
      if Value'Length < 2 or else Value (Value'First) /= '/' or else Value (Value'Last) = '/' then
         return False;
      end if;
      for Index in Start .. Value'Last loop
         if Value (Index) = '/' then
            if Index = Start or else Value (Start .. Index - 1) in "." | ".." then return False; end if;
            Start := Index + 1;
         end if;
      end loop;
      return Value (Start .. Value'Last) not in "." | "..";
   end Is_Path;

   procedure Emit (Output : in out Text; Name, Raw : String) is
   begin
      Append (Output, Name & ' ' & Image (Interfaces.Unsigned_64 (Raw'Length)) & ASCII.LF & Raw & ASCII.LF);
   end Emit;

   function Header (Domain, Operation : String; Version : Positive := 1) return String is
      Output : Text := To_Unbounded_String ("model_runner-record 1" & ASCII.LF);
   begin
      Emit (Output, "schema_id", "model_runner.qualified-" & Domain & "-request");
      Emit (Output, "schema_version", Image (Interfaces.Unsigned_64 (Version)));
      Emit (Output, "entity_id", Operation);
      Emit (Output, "revision", "1");
      return To_String (Output);
   end Header;

   function Digest_Record (Domain, Raw : String; Version : Positive := 1) return String is
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
      procedure Frame (Value : String) is
         Size : Interfaces.Unsigned_64 := Interfaces.Unsigned_64 (Value'Length);
         Bytes : Ada.Streams.Stream_Element_Array (1 .. 8);
      begin
         for Index in reverse Bytes'Range loop
            Bytes (Index) := Ada.Streams.Stream_Element (Size mod 256);
            Size := Size / 256;
         end loop;
         GNAT.SHA256.Update (Hash, Bytes);
         GNAT.SHA256.Update (Hash, Value);
      end Frame;
   begin
      Frame ("qualified-" & Domain & "-request-v" & Image (Interfaces.Unsigned_64 (Version)));
      Frame (Raw);
      return GNAT.SHA256.Digest (Hash);
   end Digest_Record;

   function Canonical_Binding (Value : Binding) return String is
      Output : Text := To_Unbounded_String (Header ("recovery", To_String (Value (Recovery_Operation))));
   begin
      for Field in Binding_Field loop
         Emit (Output, Field_Name (Field), To_String (Value (Field)));
      end loop;
      if Length (Output) > Maximum_Record_Bytes then
         raise Constraint_Error with "complete native recovery record exceeds its bound";
      end if;
      return To_String (Output);
   end Canonical_Binding;

   function Request_Digest (Value : Binding) return String is
     (Digest_Record ("recovery", Canonical_Binding (Value)));

   function Validate (Value : Binding) return Operation_Result is separate;

   function Matches_Integration (Value : Binding; Original : C.Binding) return Boolean is
      type Field_Pair is record
         Recovery : Binding_Field;
         Integration : C.Binding_Field;
      end record;
      Shared : constant array (Positive range <>) of Field_Pair :=
        [(Execution_Operation, C.Execution_Operation), (Integration_Operation, C.Integration_Operation),
         (Generation, C.Generation), (Invocation, C.Invocation), (Project, C.Project),
         (Project_Directory, C.Project_Directory), (Task_Id, C.Task_Id), (Task_Revision, C.Task_Revision),
         (Workspace, C.Workspace)];
   begin
      if Validate (Value).Kind /= Success or else C.Validate (Original, Historical => True).Kind /= Success then
         return False;
      elsif To_String (Value (Integration_Request)) /= C.Canonical_Binding (Original)
        or else To_String (Value (Integration_Request_SHA256)) /= C.Request_Digest (Original)
      then
         return False;
      end if;
      for Pair of Shared loop
         if Value (Pair.Recovery) /= Original (Pair.Integration) then return False; end if;
      end loop;
      return True;
   end Matches_Integration;

   function Encode_Request (Value : Binding) return String is
      Output : Text := To_Unbounded_String
        ("{""schema_version"":1,""kind"":""qualified-recovery-request-v1"",""request_sha256"":"
         & Quoted (Request_Digest (Value)) & ",""binding"":{");
   begin
      for Field in Binding_Field loop
         Append (Output, (if Field = Binding_Field'First then "" else ",")
                 & Quoted (Field_Name (Field)) & ':' & Quoted (To_String (Value (Field))));
      end loop;
      Append (Output, "}}");
      if Length (Output) > Maximum_Request_Bytes then
         raise Constraint_Error with "complete native recovery envelope exceeds its bound";
      end if;
      return To_String (Output);
   end Encode_Request;

   procedure Decode_Request (Payload : String; Value : out Binding; Result : out Operation_Result) is separate;

   function Encode_Claim (Value : Binding) return String is
      function Q (Field : Binding_Field) return String is (Quoted (To_String (Value (Field))));
   begin
      return "{""schema_version"":1,""kind"":""qualified-recovery-claim-v1"",""execution_operation"":"
        & Q (Execution_Operation) & ",""integration_operation"":" & Q (Integration_Operation)
        & ",""recovery_operation"":" & Q (Recovery_Operation) & ",""preimage_sha256"":" & Q (Preimage_SHA256)
        & ",""failure_id"":" & Q (Failure_Id) & ",""failure_sha256"":" & Q (Failure_SHA256)
        & ",""coordinator_policy"":" & Q (Coordinator_Policy) & ",""lease_resource"":" & Q (Lease_Resource)
        & ",""lease_owner"":" & Q (Lease_Owner) & ",""fence"":" & Q (Fence) & "}";
   end Encode_Claim;

   function Encode_Authorization
     (Value : Binding; Issued_At, Expires_At : Interfaces.Unsigned_64; Authorization_Id : String) return String is
   begin
      if Issued_At = 0 or else Expires_At <= Issued_At or else Expires_At - Issued_At > 300
        or else not Is_SHA256 (Authorization_Id)
      then
         raise Constraint_Error with "invalid native recovery authorization interval or identity";
      end if;
      return "{""schema_version"":1,""kind"":""qualified-recovery-authorization-v1"",""request_sha256"":"
        & Quoted (Request_Digest (Value)) & ",""issuer"":" & Quoted (To_String (Value (Issuer)))
        & ",""decision"":""authorized"",""authorization_id"":" & Quoted (Authorization_Id)
        & ",""issued_at"":" & Quoted (Image (Issued_At)) & ",""expires_at"":" & Quoted (Image (Expires_At)) & "}";
   end Encode_Authorization;
end Quality_Manager.Recovery_Contracts;
