with Ada.Characters.Handling;
with Ada.Streams;
with Ada.Strings.Fixed;
with GNAT.SHA256;
with Jsonlib.Serializers;

package body Quality_Manager.Integration_Contracts is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;

   function Field_Name (Field : Binding_Field) return String is
     (if Field = Task_Id then "task" else Ada.Characters.Handling.To_Lower (Field'Image));

   function Image (Value : Interfaces.Unsigned_64) return String is
     (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Both));

   function Quoted (Value : String) return String is ('"' & Jsonlib.Serializers.Escape (Value) & '"');

   function Request_Version (Value : Binding) return Positive is
     (if Length (Value (Original_Source_SHA256)) = 0 then 1 else 2);

   function Included (Value : Binding; Field : Binding_Field) return Boolean is
     (Field /= Original_Source_SHA256 or else Request_Version (Value) = 2);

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

   function Validate_Field (Field : Binding_Field; Raw : String) return Operation_Result is
   begin
      if Raw'Length not in 1 .. 4_096
        or else (for some Byte of Raw => Byte < ' ' or else Byte = ASCII.DEL)
        or else Ada.Strings.Fixed.Trim (Raw, Ada.Strings.Both) = ""
      then
         return Make_Result (Integrity_Error, "incomplete native integration binding", "qm.integration.fields");
      end if;
      case Field is
         when Candidate | Coordinator_Policy | Original_Source_SHA256 | Qualification_SHA256 | Verifier_SHA256 =>
            if not Is_SHA256 (Raw) then
               return Make_Result (Integrity_Error, "invalid integration SHA-256", "qm.integration.digest");
            end if;
         when Execution_Operation | Integration_Operation =>
            if not Is_Operation (Raw) then
               return Make_Result (Integrity_Error, "invalid integration operation", "qm.integration.operation");
            end if;
         when Fence | Generation =>
            if not Is_Number (Raw) then
               return Make_Result (Integrity_Error, "noncanonical integration number", "qm.integration.number");
            end if;
         when Project_Directory | Workspace_Directory =>
            if not Is_Path (Raw) then
               return Make_Result (Integrity_Error, "noncanonical integration path", "qm.integration.path");
            end if;
         when others => null;
      end case;
      return Make_Result (Success);
   end Validate_Field;

   function Validate (Value : Binding; Historical : Boolean := False) return Operation_Result is
   begin
      for Field in Binding_Field loop
         if not (Historical and then not Included (Value, Field)) then
            declare
               Result : constant Operation_Result := Validate_Field (Field, To_String (Value (Field)));
            begin
               if Result.Kind /= Success then return Result; end if;
            end;
         end if;
      end loop;
      if Value (Execution_Operation) = Value (Integration_Operation) then
         return Make_Result (Integrity_Error, "execution and integration operations coincide", "qm.integration.alias");
      end if;
      return Make_Result (Success);
   end Validate;

   function Canonical_Binding (Value : Binding) return String is
      Record_Text : Text := To_Unbounded_String ("model_runner-record 1" & ASCII.LF);
      procedure Emit (Name, Raw : String) is
      begin
         Append (Record_Text, Name & ' ' & Image (Interfaces.Unsigned_64 (Raw'Length)) & ASCII.LF & Raw & ASCII.LF);
      end Emit;
   begin
      Emit ("schema_id", "model_runner.qualified-integration-request");
      Emit ("schema_version", Image (Interfaces.Unsigned_64 (Request_Version (Value))));
      Emit ("entity_id", To_String (Value (Integration_Operation)));
      Emit ("revision", "1");
      for Field in Binding_Field loop
         if Included (Value, Field) then Emit (Field_Name (Field), To_String (Value (Field))); end if;
      end loop;
      return To_String (Record_Text);
   end Canonical_Binding;

   function Outcome_Digest (Payload : String) return String is
     (GNAT.SHA256.Digest
        (if Payload'Length > 0 and then Payload (Payload'Last) = ASCII.LF
         then Payload (Payload'First .. Payload'Last - 1) else Payload));

   function Request_Digest (Value : Binding) return String is
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
      procedure Frame (Raw : String) is
         Size : Interfaces.Unsigned_64 := Interfaces.Unsigned_64 (Raw'Length);
         Header : Ada.Streams.Stream_Element_Array (1 .. 8);
      begin
         for Index in reverse Header'Range loop
            Header (Index) := Ada.Streams.Stream_Element (Size mod 256);
            Size := Size / 256;
         end loop;
         GNAT.SHA256.Update (Hash, Header);
         GNAT.SHA256.Update (Hash, Raw);
      end Frame;
   begin
      Frame ("qualified-integration-request-v" & Image (Interfaces.Unsigned_64 (Request_Version (Value))));
      Frame (Canonical_Binding (Value));
      return GNAT.SHA256.Digest (Hash);
   end Request_Digest;

   function Encode_Request (Value : Binding) return String is
      Output : Text := To_Unbounded_String
        ("{""schema_version"":" & Image (Interfaces.Unsigned_64 (Request_Version (Value)))
         & ",""kind"":""qualified-integration-request-v"
         & Image (Interfaces.Unsigned_64 (Request_Version (Value))) & """,""request_sha256"":"
         & Quoted (Request_Digest (Value)) & ",""binding"":{");
   begin
      for Field in Binding_Field loop
         if Included (Value, Field) then
            Append (Output, (if Field = Binding_Field'First then "" else ",")
                    & Quoted (Field_Name (Field)) & ':' & Quoted (To_String (Value (Field))));
         end if;
      end loop;
      return To_String (Output) & "}}";
   end Encode_Request;

   function Matches_Candidate
     (Value : Binding; Candidate : Quality_Manager.Candidates.Evidence; Project_Path : String) return Boolean is
     (Value (Project) = Candidate.Native.Project_Id and then To_String (Value (Project_Directory)) = Project_Path
      and then Value (Task_Id) = Candidate.Native.Task_Id
      and then Value (Task_Revision) = Candidate.Native.Task_Revision
      and then Value (Baseline) = Candidate.Native.Source_Fingerprint
      and then Value (Execution_Policy) = Candidate.Native.Execution_Policy
      and then Value (Execution_Operation) = Candidate.Native.Operation_Id
      and then To_String (Value (Generation)) = Image (Candidate.Native.Generation)
      and then Value (Workspace) = Candidate.Native.Workspace_Id
      and then Value (Invocation) = Candidate.Native.Invocation_Id
      and then Value (Integration_Contracts.Candidate) = Candidate.Candidate_Id
      and then Value (Qualification) = Candidate.Qualification_Digest);

   procedure Decode_Request
     (Payload : String; Value : out Binding; Result : out Operation_Result;
      Historical : Boolean := False) is separate;

   function Encode_Claim (Value : Binding) return String is
      function Q (Field : Binding_Field) return String is (Quoted (To_String (Value (Field))));
   begin
      return "{""schema_version"":1,""kind"":""qualified-integration-claim-v1"",""execution_operation"":"
        & Q (Execution_Operation) & ",""integration_operation"":" & Q (Integration_Operation)
        & ",""candidate_id"":" & Q (Candidate) & ",""qualification_id"":" & Q (Qualification)
        & ",""qualification_sha256"":" & Q (Qualification_SHA256)
        & ",""coordinator_policy"":" & Q (Coordinator_Policy)
        & ",""lease_resource"":" & Q (Lease_Resource) & ",""lease_owner"":" & Q (Lease_Owner)
        & ",""fence"":" & Q (Fence) & "}";
   end Encode_Claim;

   function Encode_Authorization
     (Value : Binding; Issued_At, Expires_At : Interfaces.Unsigned_64; Authorization_Id : String) return String is
   begin
      if Validate (Value).Kind /= Success or else not Is_SHA256 (Authorization_Id) or else Issued_At = 0
        or else Expires_At <= Issued_At or else Expires_At - Issued_At > 300
      then
         raise Constraint_Error with "invalid admitted integration decision";
      end if;
      return "{""schema_version"":1,""kind"":""qualified-integration-authorization-v1"",""request_sha256"":"
        & Quoted (Request_Digest (Value)) & ",""issuer"":" & Quoted (To_String (Value (Issuer)))
        & ",""decision"":""authorized"",""issued_at"":" & Quoted (Image (Issued_At))
        & ",""expires_at"":" & Quoted (Image (Expires_At))
        & ",""authorization_id"":" & Quoted (Authorization_Id) & "}";
   end Encode_Authorization;
end Quality_Manager.Integration_Contracts;
