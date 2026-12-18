with Quality_Manager.Production;
with GNAT.SHA256;

separate (Quality_Manager_Test_Suite)
procedure Test_Production (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package P renames Quality_Manager.Production;
   package R renames Quality_Manager.Results;
   function Id (Name : String) return P.Text is (To_Unbounded_String (GNAT.SHA256.Digest (Name)));
   Value : P.Binding;
begin
   Assert (P.Fingerprint (Value) = "", "empty contract");
   for Name in P.Repository loop
      Value.Sources (Name) := To_Unbounded_String (GNAT.SHA256.Digest (Name'Image) (1 .. 40));
   end loop;
   Value.Deployment := Id ("deployment");
   Value.Policy := Id ("policy");
   Value.Verifier := Id ("verifier");
   declare
      Bytes : constant String := P.Canonical (Value);
      Digest : constant String := P.Fingerprint (Value);
      Changed : String := Bytes;
      Copy : P.Binding := Value;
   begin
      Assert (P.Validate (Value, Bytes, Digest).Kind = R.Success, "exact contract");
      Assert (P.Validate (Value, "", Digest).Kind = R.Invalid_Request, "missing bytes");
      Assert (P.Validate (Value, Bytes, GNAT.SHA256.Digest ("wrong")).Kind = R.Integrity_Error, "wrong SHA");
      Changed (Ada.Strings.Fixed.Index (Changed, "95")) := '8';
      Assert (P.Validate (Value, Changed, GNAT.SHA256.Digest (Changed)).Kind = R.Incompatible_Contract,
              "lowered availability threshold");
      Changed := Bytes;
      Changed (Ada.Strings.Fixed.Index (Changed, ":1,") + 1) := '2';
      Assert (P.Validate (Value, Changed, Digest).Kind = R.Incompatible_Contract, "wrong version");
      for Name in P.Repository loop
         Copy := Value;
         Copy.Sources (Name) := To_Unbounded_String (String'(1 .. 40 => 'a'));
         Assert (P.Validate (Copy, Bytes, Digest).Kind = R.Incompatible_Contract, "revision substitution");
      end loop;
      Copy := Value;
      Copy.Policy := To_Unbounded_String (String'(1 .. 64 => '0'));
      Assert (P.Canonical (Copy) = "", "zero policy");
   end;
end Test_Production;
