with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Strings.Fixed;
with GNAT.SHA256;
with Interfaces;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Model;

package body Quality_Manager.Integrations.Runner.Candidate_Checks is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;
   use type Jsonlib.Documents.Value_Kind;
   package C renames Quality_Manager.Candidates;
   package Q renames Quality_Manager.Qualification;
   package D renames Jsonlib.Documents;
   Maximum_Bytes : constant := 524_288;
   type Words is array (Positive range <>) of Unbounded_String;

   function Payload (Value : Report) return String is (To_String (Value.JSON));
   function Witness_Of (Value : Report) return Q.Witness is (Value.Native);

   function Clock return Interfaces.Unsigned_64 is
     (Interfaces.Unsigned_64 (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));

   function Image (Value : Interfaces.Unsigned_64) return String is
     (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Both));

   function SHA256 (Text : String) return Boolean is
     (Text'Length = 64 and then (for all Byte of Text => Byte in '0' .. '9' | 'a' .. 'f'));

   function Safe_Text (Text : String; Limit : Positive) return Boolean is
     (Text'Length in 1 .. Limit and then (for all Byte of Text => Byte >= ' ' and then Byte /= ASCII.DEL));

   function Valid_Input (Project_Path, Verification_Id, Policy_Digest : String; Seconds : Positive) return Boolean is
     (Safe_Text (Project_Path, 4_096) and then Safe_Text (Verification_Id, 128)
      and then SHA256 (Policy_Digest) and then Seconds <= 300);

   function Matches_Envelope (Doc : D.Document; Verification_Id : String; Candidate : C.Evidence) return Boolean;

   function Field (Doc : D.Document; Root : D.Node; Name : String; Kind : D.Value_Kind) return D.Node is
      Value : constant D.Node := Doc.Member (Root, Name);
   begin
      if not D.Is_Present (Value) or else Doc.Kind (Value) /= Kind then raise Constraint_Error; end if;
      return Value;
   end Field;

   function Text (Doc : D.Document; Root : D.Node; Name : String; Limit : Positive := 1_024) return String is
      Value : constant String := Doc.As_String (Field (Doc, Root, Name, D.String_Value));
   begin
      if Value'Length not in 1 .. Limit
        or else (for some Byte of Value => Byte < ' ' or else Byte = ASCII.DEL)
      then raise Constraint_Error; end if;
      return Value;
   end Text;

   function Matches_Envelope (Doc : D.Document; Verification_Id : String; Candidate : C.Evidence) return Boolean is
     (Doc.Length (Doc.Root) = 8
      and then Text (Doc, Doc.Root, "candidate_id") = To_String (Candidate.Candidate_Id)
      and then Text (Doc, Doc.Root, "verification_id") = Verification_Id
      and then Text (Doc, Doc.Root, "operation_id") = To_String (Candidate.Native.Operation_Id));

   procedure Parse (Raw : String; Doc : out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Raw, Doc, Error,
         (Max_Depth => 4, Max_Length => Maximum_Bytes, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      if Jsonlib.Errors.Failed (Error) or else Doc.Kind (Doc.Root) /= D.Object_Value then
         raise Constraint_Error;
      end if;
   end Parse;

   procedure Validate_Logs (Doc : D.Document) is
      Logs : constant D.Node := Field (Doc, Doc.Root, "logs", D.Array_Value);
   begin
      if Doc.Length (Logs) not in 1 .. 256 then raise Constraint_Error; end if;
      for Index in 1 .. Doc.Length (Logs) loop
         declare
            Log : constant D.Node := Doc.Element (Logs, Index);
         begin
            if Doc.Kind (Log) /= D.Object_Value or else Doc.Length (Log) /= 2
              or else Text (Doc, Log, "id", 128)'Length = 0
              or else not SHA256 (Text (Doc, Log, "sha256"))
            then raise Constraint_Error; end if;
         end;
      end loop;
   end Validate_Logs;

   function Matches_Subject (Doc : D.Document; Verification_Id : String; Candidate : C.Evidence) return Boolean is
     (Text (Doc, Doc.Root, "candidate_id") = To_String (Candidate.Candidate_Id)
      and then Text (Doc, Doc.Root, "project_id") = To_String (Candidate.Native.Project_Id)
      and then Text (Doc, Doc.Root, "task_id") = To_String (Candidate.Native.Task_Id)
      and then Text (Doc, Doc.Root, "generation") = Image (Candidate.Native.Generation)
      and then Text (Doc, Doc.Root, "workspace_id") = To_String (Candidate.Native.Workspace_Id)
      and then Text (Doc, Doc.Root, "invocation_id") = To_String (Candidate.Native.Invocation_Id)
      and then Text (Doc, Doc.Root, "verification_id") = Verification_Id);

   procedure Validate_Metadata (Doc : D.Document) is
   begin
      if Doc.Length (Doc.Root) /= 16
        or else Doc.As_Integer (Field (Doc, Doc.Root, "schema_version", D.Integer_Value)) /= 1
        or else Text (Doc, Doc.Root, "contract") /= "native-candidate-verification-v1"
        or else Text (Doc, Doc.Root, "scope") /= "workspace"
        or else not SHA256 (Text (Doc, Doc.Root, "candidate_descriptor_sha256"))
        or else not SHA256 (Text (Doc, Doc.Root, "verification_sha256"))
        or else not SHA256 (Text (Doc, Doc.Root, "checked_source_sha256"))
        or else Text (Doc, Doc.Root, "profile")'Length = 0
        or else Text (Doc, Doc.Root, "workspace_fingerprint")'Length = 0
      then raise Constraint_Error; end if;
      Validate_Logs (Doc);
   end Validate_Metadata;

   procedure Validate_Receipt
     (Raw, Identity, Verification_Id : String; Candidate : C.Evidence) is
      Doc : D.Document;
   begin
      if not SHA256 (Identity)
        or else Identity /= GNAT.SHA256.Digest ("native-candidate-verification-v1" & ASCII.NUL & Raw)
      then raise Constraint_Error; end if;
      Parse (Raw, Doc);
      Validate_Metadata (Doc);
      if not Matches_Subject (Doc, Verification_Id, Candidate) then raise Constraint_Error; end if;
   end Validate_Receipt;

   procedure Validate_Operation (Raw, Project_Path : String; Candidate : C.Evidence) is
      Doc : D.Document;
      Reply : JSON_CLI.Response;
      Snapshot : Task_Snapshot;
      Result : Operation_Result;
      Expected : constant Execution_Request :=
        (Project_Path => To_Unbounded_String (Project_Path), Task_Id => Candidate.Native.Task_Id,
         Operation_Id => Candidate.Native.Operation_Id, Expected_Task_Revision => Candidate.Native.Task_Revision,
         Expected_Project_Identity => Candidate.Native.Project_Id,
         Expected_Source_Fingerprint => Candidate.Native.Source_Fingerprint,
         Execution_Policy => Candidate.Native.Execution_Policy, Timeout_Seconds => 60);
   begin
      Parse (Raw, Doc);
      if Doc.As_Integer (Field (Doc, Doc.Root, "schema_version", D.Integer_Value)) /= 1
        or else Text (Doc, Doc.Root, "kind") /= "work-operation"
      then raise Constraint_Error; end if;
      Reply.Status := Make_Result (Success);
      Reply.Document := To_Unbounded_String (Raw);
      Decode_Snapshot (Reply, Snapshot, Result);
      if Result.Kind /= Success then raise Constraint_Error; end if;
      Validate_Execution (Snapshot, Expected, Result);
      if Result.Kind /= Success or else Snapshot.State /= Awaiting_Integration_State
        or else To_String (Snapshot.Execution_Generation) /= Image (Candidate.Native.Generation)
        or else Snapshot.Workspace_Id /= Candidate.Native.Workspace_Id
      then raise Constraint_Error; end if;
   end Validate_Operation;

   procedure Inspect
     (Item : Adapter; Project_Path : String; Candidate : C.Evidence;
      Verification_Id, Policy_Digest : String; Value : out Report;
      Result : out Operation_Result; Valid_For_Seconds : Positive := 120) is
      Args : Processes.String_Vectors.Vector;
      Reply : JSON_CLI.Response;
      Doc : D.Document;
      Started, Finished : Interfaces.Unsigned_64;
   begin
      Value := (others => <>);
      Result := C.Validate (Candidate, Quality_Manager.Model.Candidate_Verifying);
      if Result.Kind /= Success then return; end if;
      if not Valid_Input (Project_Path, Verification_Id, Policy_Digest, Valid_For_Seconds) then
         Result := Make_Result
           (Invalid_Request, "invalid native candidate inspection binding", "qm.native-check.input");
         return;
      elsif Length (Item.Candidate_Evidence_Executable) = 0 then
         Result := Make_Result (Not_Ready, "native candidate SDK adapter is not configured", "qm.native-check.adapter");
         return;
      end if;
      Started := Clock;
      if Started > Interfaces.Unsigned_64'Last - Interfaces.Unsigned_64 (Valid_For_Seconds) then
         raise Constraint_Error;
      end if;
      for Word of Words'[To_Unbounded_String ("--project"), To_Unbounded_String (Project_Path),
                   To_Unbounded_String ("--candidate"), Candidate.Candidate_Id,
                   To_Unbounded_String ("--verification"), To_Unbounded_String (Verification_Id),
                   To_Unbounded_String ("--operation"), Candidate.Native.Operation_Id,
                   To_Unbounded_String ("--format"), To_Unbounded_String ("json")]
      loop
         Args.Append (Word);
      end loop;
      JSON_CLI.Execute
        (Executable => To_String (Item.Candidate_Evidence_Executable), Arguments => Args,
         Working_Directory => To_String (Item.Working_Directory), Environment => Item.Environment,
         Contract => JSON_CLI.Model_Runner_Contract, Schema_Version => 1, Timeout_Seconds => 60,
         Output_Limit => Maximum_Bytes, Result => Reply,
         Discriminator_Name => "kind", Discriminator_Value => "native-candidate-verification-evidence-v1");
      Result := Reply.Status;
      if Result.Kind /= Success then return; end if;
      Parse (To_String (Reply.Document), Doc);
      if not Matches_Envelope (Doc, Verification_Id, Candidate) then raise Constraint_Error; end if;
      Validate_Receipt
        (Doc.As_String (Field (Doc, Doc.Root, "receipt", D.String_Value)),
         Text (Doc, Doc.Root, "receipt_sha256"), Verification_Id, Candidate);
      Validate_Operation
        (Doc.As_String (Field (Doc, Doc.Root, "operation_outcome", D.String_Value)), Project_Path, Candidate);
      Finished := Clock;
      if Finished < Started or else Finished >= Started + Interfaces.Unsigned_64 (Valid_For_Seconds) then
         Result := Make_Result (Stale_Evidence, "native inspection window expired", "qm.native-check.expired");
         return;
      end if;
      Value.JSON := Reply.Document;
      Value.Native :=
        (Version => 1, Producer => Q.Native_Verifier, State => Q.Satisfied,
         Subject_Digest => To_Unbounded_String (C.Qualification_Binding (Candidate)),
         Policy_Digest => To_Unbounded_String (Policy_Digest),
         Evidence_Id => To_Unbounded_String ("native-candidate-verification:" & Text (Doc, Doc.Root, "receipt_sha256")),
         Evidence_Digest => To_Unbounded_String (GNAT.SHA256.Digest (Payload (Value))),
         Observed_At => Finished, Valid_Until => Started + Interfaces.Unsigned_64 (Valid_For_Seconds));
      Result := Make_Result (Success);
   exception
      when Constraint_Error =>
         Value := (others => <>);
         Result := Make_Result
           (Integrity_Error, "native candidate evidence is incomplete or substituted", "qm.native-check.evidence");
   end Inspect;
end Quality_Manager.Integrations.Runner.Candidate_Checks;
