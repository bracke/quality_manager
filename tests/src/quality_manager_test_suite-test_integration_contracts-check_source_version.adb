with Ada.Streams;
with GNAT.SHA256;

separate (Quality_Manager_Test_Suite.Test_Integration_Contracts)
procedure Check_Source_Version is
   --  The legacy record has an independently executed native golden vector in the parent case.
   Legacy : C.Binding := Value;
   Source : constant String := [1 .. 64 => 'e'];
   Member : constant String := ",""original_source_sha256"":""" & Source & '"';

   function Current_Digest return String is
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
      Record_V2 : constant String := Replace
        (Replace (C.Canonical_Binding (Legacy), "schema_version 1" & ASCII.LF & "1" & ASCII.LF,
                  "schema_version 1" & ASCII.LF & "2" & ASCII.LF),
         ASCII.LF & "project ", ASCII.LF & "original_source_sha256 64" & ASCII.LF & Source & ASCII.LF & "project ");
   begin
      Frame ("qualified-integration-request-v2");
      Frame (Record_V2);
      return GNAT.SHA256.Digest (Hash);
   end Current_Digest;

   procedure Reject (Raw : String) is
   begin
      C.Decode_Request (Raw, Loaded, Result);
      Assert (Result.Kind /= Success and then Loaded = C.Binding'[others => Null_Unbounded_String],
              "invalid source-bound request exposed a partial binding");
   end Reject;
begin
   for Field in C.Binding_Field loop
      if C.Field_Name (Field) = "original_source_sha256" then Legacy (Field) := Null_Unbounded_String; end if;
   end loop;
   declare
      Old : constant String := C.Encode_Request (Legacy);
      Digest : constant String := Current_Digest;
      Header : constant String := Replace
        (Replace (Replace (Old, """schema_version"":1", """schema_version"":2"),
                  "qualified-integration-request-v1", "qualified-integration-request-v2"),
         C.Request_Digest (Legacy), Digest);
      Current : constant String := Header (Header'First .. Header'Last - 2) & Member & "}}";
   begin
      C.Decode_Request (Current, Loaded, Result);
      Assert (Result.Kind = Success, "committed native source-bound v2 request refused: " & Message (Result));
      Assert (C.Request_Digest (Loaded) = Digest
              and then Ada.Strings.Fixed.Index
                (C.Encode_Request (Loaded), Member (Member'First + 1 .. Member'Last)) > 0,
              "native original source digest was omitted, relabelled or left out of the request hash");
      Reject (Replace (Current, Source, [1 .. 64 => 'f']));
      Reject (Replace (Current, Source, [1 .. 64 => 'E']));
      Reject (Replace (Current, Source, [1 .. 63 => 'e']));
      Reject (Header);
      Reject (Replace (Current, """baseline"":", """unknown"":"));
      Reject (Replace (Current, """schema_version"":2", """schema_version"":3"));
      Reject (Old);
      Assert (C.Validate (Legacy).Kind = Integrity_Error,
              "historical request cannot satisfy current authority validation");
      C.Decode_Request (Old, Loaded, Result, Historical => True);
      Assert (Result.Kind = Success and then Loaded = Legacy
              and then C.Encode_Request (Loaded) = Old,
              "historical request must retain its exact version, bytes and digest");
      C.Decode_Request (Replace (Current, Source, ""), Loaded, Result, Historical => True);
      Assert (Result.Kind /= Success and then Loaded = C.Binding'[others => Null_Unbounded_String],
              "historical decoding cannot downgrade a v2 request with a missing source digest");
      declare
         Reply : Unbounded_String;
         Refused : Boolean := False;
      begin
         begin
            Reply := To_Unbounded_String (C.Encode_Authorization (Legacy, 100, 200, [1 .. 64 => 'a']));
         exception
            when Constraint_Error => Refused := True;
         end;
         Assert (Refused and then Length (Reply) = 0, "legacy request cannot mint a current authorization");
      end;
   end;
end Check_Source_Version;
