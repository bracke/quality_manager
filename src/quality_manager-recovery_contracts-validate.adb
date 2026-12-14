separate (Quality_Manager.Recovery_Contracts)
function Validate (Value : Binding) return Operation_Result is
   function Field_Valid (Field : Binding_Field; Raw : String) return Boolean is
   begin
      if Field = Integration_Request then
         return Raw'Length in 1 .. Maximum_Record_Bytes
           and then (for all Byte of Raw => (Byte >= ' ' or else Byte = ASCII.LF) and then Byte /= ASCII.DEL);
      elsif Raw'Length not in 1 .. 4_096
        or else (for some Byte of Raw => Byte < ' ' or else Byte = ASCII.DEL)
        or else Ada.Strings.Fixed.Trim (Raw, Ada.Strings.Both) = ""
      then
         return False;
      end if;
      if Field in Coordinator_Policy | Failure_SHA256 | Integration_Outcome_SHA256 | Integration_Request_SHA256
        | Preimage_SHA256 | Verifier_SHA256
      then
         return Is_SHA256 (Raw);
      elsif Field in Execution_Operation | Integration_Operation | Recovery_Operation then
         return Is_Operation (Raw);
      elsif Field in Fence | Generation then
         return Is_Number (Raw);
      elsif Field = Project_Directory then
         return Is_Path (Raw);
      end if;
      return True;
   end Field_Valid;

   Original : constant String := To_String (Value (Integration_Request));
   function Original_Version return Natural is
   begin
      for Version in 1 .. 2 loop
         declare
            Prefix : constant String := Header ("integration", To_String (Value (Integration_Operation)), Version);
         begin
            if Original'Length > Prefix'Length
              and then Original (Original'First .. Original'First + Prefix'Length - 1) = Prefix
            then return Version; end if;
         end;
      end loop;
      return 0;
   end Original_Version;
   Version : constant Natural := Original_Version;
begin
   for Field in Binding_Field loop
      if not Field_Valid (Field, To_String (Value (Field))) then
         return Make_Result (Integrity_Error, "incomplete native recovery binding", "qm.recovery.fields");
      end if;
   end loop;
   if Value (Recovery_Operation) = Value (Integration_Operation)
     or else Value (Recovery_Operation) = Value (Execution_Operation)
     or else Value (Integration_Operation) = Value (Execution_Operation)
   then
      return Make_Result (Integrity_Error, "recovery operation aliases an original operation", "qm.recovery.alias");
   elsif Version = 0 then
      return Make_Result
        (Integrity_Error, "embedded original native request has incompatible provenance", "qm.recovery.original");
   elsif Digest_Record ("integration", Original, Version) /= To_String (Value (Integration_Request_SHA256)) then
      return Make_Result
        (Integrity_Error, "original integration request digest differs", "qm.recovery.original-digest");
   end if;
   declare
      Complete : constant String := Canonical_Binding (Value);
      pragma Unreferenced (Complete);
   begin
      return Make_Result (Success);
   end;
exception
   when Constraint_Error =>
      return Make_Result (Integrity_Error, "complete native recovery binding exceeds its bound", "qm.recovery.bound");
end Validate;
