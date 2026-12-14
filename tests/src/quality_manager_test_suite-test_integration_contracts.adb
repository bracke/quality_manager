separate (Quality_Manager_Test_Suite)
procedure Test_Integration_Contracts (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package C renames Quality_Manager.Integration_Contracts;
   use Quality_Manager.Results;
   use type C.Binding;
   use type C.Binding_Field;
   Value, Changed, Loaded : C.Binding;
   Result : Operation_Result;

   function Replace (Payload, Before, After : String) return String is
      Cut : constant Natural := Ada.Strings.Fixed.Index (Payload, Before);
   begin
      Assert (Cut > 0, "wire test mutation names an existing field: " & Before);
      return Payload (Payload'First .. Cut - 1) & After & Payload (Cut + Before'Length .. Payload'Last);
   end Replace;

   procedure Refuse (Payload : String; Expected : Result_Kind := Integrity_Error) is
   begin
      C.Decode_Request (Payload, Loaded, Result);
      Assert (Result.Kind = Expected and then Loaded = C.Binding'[others => Null_Unbounded_String],
              "malformed native request produces no binding: " & Result.Kind'Image & " " & Message (Result));
   end Refuse;

   procedure Bad_Field (Field : C.Binding_Field; Raw : String) is
   begin
      Changed := Value;
      Changed (Field) := To_Unbounded_String (Raw);
      Refuse (C.Encode_Request (Changed),
              (if Field = C.Original_Source_SHA256 and then Raw = "" then Incompatible_Contract else Integrity_Error));
   end Bad_Field;

   procedure Check_Decision_Limits is
   begin
      for Invalid in 1 .. 5 loop
         declare
            Raw : Unbounded_String;
            Raised : Boolean := False;
         begin
            begin
               Raw := To_Unbounded_String (C.Encode_Authorization
                 (Value, (if Invalid = 1 then 0 else 100),
                  (case Invalid is when 2 => 100, when 3 => 99, when 4 => 401, when others => 200),
                  (if Invalid = 5 then "not-a-sha256" else [1 .. 64 => 'e'])));
            exception
               when Constraint_Error => Raised := True;
            end;
            Assert (Raised and then Length (Raw) = 0, "invalid decision cannot be emitted");
         end;
      end loop;
   end Check_Decision_Limits;
   procedure Check_Context_Codec is separate;
   procedure Check_Outcomes is separate;
   procedure Check_Authority_Options is separate;
   procedure Check_Source_Version is separate;
begin
   for Field in C.Binding_Field loop
      Value (Field) := To_Unbounded_String (C.Field_Name (Field) & "-fixture");
   end loop;
   Value (C.Candidate) := To_Unbounded_String ([1 .. 64 => 'a']);
   Value (C.Coordinator_Policy) := To_Unbounded_String ([1 .. 64 => 'b']);
   Value (C.Qualification_SHA256) := To_Unbounded_String ([1 .. 64 => 'c']);
   Value (C.Verifier_SHA256) := To_Unbounded_String ([1 .. 64 => 'd']);
   Value (C.Original_Source_SHA256) := To_Unbounded_String ([1 .. 64 => 'e']);
   Value (C.Generation) := To_Unbounded_String ("18446744073709551615");
   Value (C.Fence) := To_Unbounded_String ("1");
   Value (C.Project_Directory) := To_Unbounded_String ("/tmp/native-project");
   Value (C.Workspace_Directory) := To_Unbounded_String ("/tmp/native-project/.model_runner/workspaces/one");
   Assert (C.Validate (Value).Kind = Success, "complete native fixture is syntactically valid");
   declare
      Legacy : C.Binding := Value;
   begin
      Legacy (C.Original_Source_SHA256) := Null_Unbounded_String;
      Assert (C.Request_Digest (Legacy) = "64a715783efbe8e68eeb4420b0e6d1c40a7fe96ca2383180c253598108c84419",
              "historical request changed its independently executed native Records golden vector");
   end;
   Check_Source_Version;
   C.Decode_Request (C.Encode_Request (Value), Loaded, Result);
   Assert (Result.Kind = Success and then Loaded = Value, "native binding retains every exact member");
   for Field in C.Binding_Field loop
      Bad_Field (Field, "");
      Bad_Field (Field, "bad" & ASCII.LF & "field");
      Bad_Field (Field, [1 .. 4_097 => 'x']);
      Bad_Field (Field, "   ");
   end loop;
   Bad_Field (C.Fence, "0");
   Bad_Field (C.Fence, "01");
   Bad_Field (C.Fence, "+1");
   Bad_Field (C.Fence, "1_0");
   Bad_Field (C.Generation, "16#10#");
   Bad_Field (C.Generation, "18446744073709551616");
   Bad_Field (C.Candidate, [1 .. 64 => 'A']);
   Bad_Field (C.Execution_Operation, "operation/one");
   Bad_Field (C.Integration_Operation, To_String (Value (C.Execution_Operation)));
   Bad_Field (C.Project_Directory, "relative/path");
   Bad_Field (C.Project_Directory, "/tmp/../project");
   Bad_Field (C.Project_Directory, "/tmp/./project");
   Bad_Field (C.Project_Directory, "/tmp//project");
   Bad_Field (C.Workspace_Directory, "/tmp/workspace/");
   Bad_Field (C.Workspace_Directory, "/tmp/..");
   declare
      Encoded : constant String := C.Encode_Request (Value);
   begin
      Refuse (Replace (Encoded, """schema_version"":2", """schema_version"":3"), Incompatible_Contract);
      Refuse (Replace (Encoded, """schema_version"":2", """schema_version"":2.0"));
      Refuse (Replace (Encoded, "qualified-integration-request-v2", "unknown-request"), Incompatible_Contract);
      Refuse (Replace (Encoded, """binding"":{", """extra"":true,""binding"":{""extra"":""x"","));
      Refuse (Replace (Encoded, """binding"":{", """binding"":{""baseline"":""duplicate"","));
      Refuse (Replace (Encoded, """binding"":{", """binding"":{""unknown"":""extension"","));
      Refuse (Replace (Encoded, """schema_version"":2", """schema_version"":2,""schema_version"":2"));
      Refuse (Replace (Encoded, C.Request_Digest (Value), [1 .. 64 => '0']));
      Refuse (Replace (Encoded, To_String (Value (C.Invocation)), "substituted-invocation"));
      Refuse (Replace (Encoded, """fence"":""1""", """fence"":1"));
      Refuse ("[]");
      Refuse ("{}");
      Refuse ([1 .. 98_305 => ' ']);
   end;
   declare
      Decision : constant String := C.Encode_Authorization (Value, 100, 400, [1 .. 64 => 'e']);
      Document : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse (Decision, Document, Error);
      Assert (not Jsonlib.Errors.Failed (Error) and then Document.Length (Document.Root) = 8,
              "native authorization has exactly the eight committed fields");
      Jsonlib.Parsers.Parse (C.Encode_Claim (Value), Document, Error);
      Assert (not Jsonlib.Errors.Failed (Error) and then Document.Length (Document.Root) = 11,
              "native claim contains only its eleven committed fields");
   end;
   Check_Decision_Limits;
   Check_Context_Codec;
   Check_Outcomes;
   Check_Authority_Options;
end Test_Integration_Contracts;
