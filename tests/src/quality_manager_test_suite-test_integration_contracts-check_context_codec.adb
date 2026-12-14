with GNAT.Strings;

separate (Quality_Manager_Test_Suite.Test_Integration_Contracts)
procedure Check_Context_Codec is
   package Contexts renames Quality_Manager.Integration_Contexts;
   package R renames Quality_Manager.Protection;
   Context, Changed, Decoded : Contexts.Context;

   procedure Decode (Payload : String; Expected : Result_Kind := Integrity_Error) is
   begin
      Contexts.Decode (Payload, Decoded, Result);
      Assert (Result.Kind = Expected, "retained context contract: " & Result.Kind'Image & " " & Message (Result));
      if Expected /= Success then
         Assert (Length (Decoded.Work_Id) = 0 and then Decoded.Baseline.Files.Is_Empty,
                 "invalid context exposes no partial independently trusted evidence");
      end if;
   end Decode;
begin
   Context.Work_Id := To_Unbounded_String ("work:context-codec");
   Context.Native := Value;
   Context.Global_Policy := Quality_Manager.Policies.Initial_Maximum;
   Context.Project_Policy := Context.Global_Policy;
   Context.Integration_Approval := To_Unbounded_String ("approval:integration");
   Context.Baseline.Source_Identity := To_Unbounded_String ("independent-baseline");
   Context.Baseline.Manifest_Digest := To_Unbounded_String ([1 .. 64 => 'a']);
   Context.Baseline.Files.Append
     (R.File_Entry'(Path => To_Unbounded_String ("src/hello.adb"), SHA256 => To_Unbounded_String ([1 .. 64 => 'b']),
                    Size => 0, Executable => False, Kind => R.Regular_File, Executable_Bits => 0));
   Context.Proposed := Context.Baseline;
   declare
      Encoded : constant String := Contexts.Encode (Context);
   begin
      Decode (Encoded, Success);
      Assert (Contexts.Encode (Decoded) = Encoded, "context retains complete policy and inventory maps");
      Decode ("[]");
      Decode ("{}");
      Decode (Encoded (Encoded'First .. Encoded'Last - 1));
      Decode ("{""extra"":true," & Encoded (Encoded'First + 1 .. Encoded'Last));
      Decode ("{""work_id"":""duplicate""," & Encoded (Encoded'First + 1 .. Encoded'Last));
      Decode (Replace (Encoded, """schema_version"":1", """schema_version"":2"), Incompatible_Contract);
      Decode (Replace (Encoded, "integration-context-v1", "unknown-context"), Incompatible_Contract);
      Decode (Replace (Encoded, """work_id"":""work:context-codec""", """work_id"":"""""));
      Decode (Replace (Encoded, """size"":""0""", """size"":""00"""));
      Decode (Replace (Encoded, """size"":""0""", """size"":""18446744073709551616"""));
      Decode (Replace (Encoded, """kind"":""REGULAR_FILE""", """kind"":""SYMLINK"""));
      Decode (Replace (Encoded, """version"":1", """version"":2"));
      Decode (Replace (Encoded, """permissions"":{", """permissions"":{""UNKNOWN"":""DENIED"","));
      Decode (Replace (Encoded, """grants"":{", """grants"":{""UNKNOWN"":""grant"","));
   end;
   declare
      Exact : Contexts.Context := Context;
      Entry_Value : R.File_Entry := Exact.Baseline.Files.First_Element;
   begin
      Exact.Baseline.Version := 2;
      Exact.Proposed.Version := 2;
      Entry_Value.Executable := True;
      Entry_Value.Executable_Bits := 8#111#;
      Exact.Baseline.Files.Replace_Element (1, Entry_Value);
      Entry_Value.Executable_Bits := 8#110#;
      Exact.Proposed.Files.Replace_Element (1, Entry_Value);
      declare
         Encoded : constant String := Contexts.Encode (Exact);
      begin
         Decode (Encoded, Success);
         Assert (Contexts.Encode (Decoded) = Encoded
                 and then Decoded.Baseline.Files.First_Element.Executable_Bits = 8#111#
                 and then Decoded.Proposed.Files.First_Element.Executable_Bits = 8#110#,
                 "retained context lost exact executable bits across restart");
         Decode (Replace (Encoded, """executable_bits"":73", """executable_bits"":-1"));
         Decode (Replace (Encoded, """executable_bits"":73", """executable_bits"":4"));
         Decode (Replace (Encoded, """executable_bits"":73", """executable_bits"":0"));
         Decode (Replace (Encoded, """executable_bits"":73", """executable_bits"":""73"""));
         Decode (Replace (Encoded, """version"":2", """version"":3"));
         Decode (Replace (Encoded, """version"":2", """version"":1"));
         Decode (Replace (Encoded, """executable_bits"":73", """executable_bits"":73,""unknown"":0"));
      end;
      Exact.Baseline.Version := 1;
      Exact.Proposed.Version := 1;
      Decode (Contexts.Encode (Exact));
   end;
   Changed := Context;
   Changed.Work_Id := To_Unbounded_String ([1 .. 1_025 => 'x']);
   Decode (Contexts.Encode (Changed));
   Changed.Work_Id := To_Unbounded_String ("bad" & ASCII.LF & "identity");
   Decode (Contexts.Encode (Changed));
   Changed := Context;
   Changed.Baseline.Files.Clear;
   Decode (Contexts.Encode (Changed));
   for Index in 1 .. R.Maximum_Files loop
      Changed.Baseline.Files.Append
        (R.File_Entry'(Path => To_Unbounded_String
           ("src/unit" & Ada.Strings.Fixed.Trim (Index'Image, Ada.Strings.Both) & ".adb"),
         SHA256 => To_Unbounded_String ([1 .. 64 => 'b']), Size => 1, Executable => False,
         Kind => R.Regular_File, Executable_Bits => 0));
   end loop;
   Decode (Contexts.Encode (Changed), Success);
   Assert (Natural (Decoded.Baseline.Files.Length) = R.Maximum_Files,
           "complete inventory at its bound is retained without truncation");
   Changed.Baseline.Files.Append (Context.Baseline.Files.First_Element);
   Decode (Contexts.Encode (Changed));
   declare
      Oversized : GNAT.Strings.String_Access := new String'(1 .. Contexts.Maximum_Bytes + 1 => ' ');
   begin
      Decode (Oversized.all);
      GNAT.Strings.Free (Oversized);
   end;
end Check_Context_Codec;
