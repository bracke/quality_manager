with Ada.Command_Line;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Interfaces;
with Jsonlib.Serializers;
with Quality_Manager.Candidates;
with Quality_Manager.Results;

--  Explicitly simulated owner transport for codec/refusal coverage; never real native qualification evidence.
procedure QM_Candidate_Checks_Fixture is
   package C renames Quality_Manager.Candidates;
   use type Quality_Manager.Results.Result_Kind;
   Expected : C.Evidence;
   Status : Quality_Manager.Results.Operation_Result;
   Mode, Receipt, Outcome, Payload : Unbounded_String;
   Digest : constant String := [1 .. 64 => 'e'];

   function Read (Path : String) return String is
      File : Ada.Text_IO.File_Type;
      Value : Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (File) loop Append (Value, Ada.Text_IO.Get_Line (File)); end loop;
      Ada.Text_IO.Close (File);
      return To_String (Value);
   end Read;

   function Q (Raw : String) return String is ('"' & Jsonlib.Serializers.Escape (Raw) & '"');

   procedure Put (Into : in out Unbounded_String; Name, Raw : String; Prefix : String := "") is
   begin
      Append (Into, ',' & Q (Name) & ':' & Q (if To_String (Mode) = Prefix & Name then "substituted" else Raw));
   end Put;

   function Number (Value : Interfaces.Unsigned_64) return String is
     (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Both));
   procedure Build_Receipt is
   begin
      Receipt := To_Unbounded_String
        ("{""schema_version"":" & (if Mode = "owner-version" then "2" else "1"));
      Put (Receipt, "contract", "native-candidate-verification-v1", "owner-");
      Put (Receipt, "scope", "workspace", "owner-");
      Put (Receipt, "candidate_id", To_String (Expected.Candidate_Id), "owner-");
      Put (Receipt, "candidate_descriptor_sha256", Digest, "owner-");
      Put (Receipt, "project_id", To_String (Expected.Native.Project_Id), "owner-");
      Put (Receipt, "task_id", To_String (Expected.Native.Task_Id), "owner-");
      Put (Receipt, "generation", Number (Expected.Native.Generation), "owner-");
      Put (Receipt, "workspace_id", To_String (Expected.Native.Workspace_Id), "owner-");
      Put (Receipt, "invocation_id", To_String (Expected.Native.Invocation_Id), "owner-");
      Put (Receipt, "verification_id", Ada.Command_Line.Argument (6), "owner-");
      Put (Receipt, "verification_sha256", Digest, "owner-");
      Put (Receipt, "profile", (if Mode = "profile-empty" then "" else "checks"));
      Put (Receipt, "workspace_fingerprint", (if Mode = "workspace-empty" then "" else "workspace-fingerprint"));
      Put (Receipt, "checked_source_sha256", Digest, "owner-");
      Append (Receipt, ",""logs"":[");
      if Mode /= "logs-empty" then
         Append (Receipt, "{""id"":" & Q (if Mode = "log-empty-id" then "" else "RES-000001")
                 & ",""sha256"":" & Q (if Mode = "log-hash" then "bad" else Digest)
                 & (if Mode = "log-extra" then ",""extra"":true" else "") & '}');
      end if;
      Append (Receipt, "]" & (if Mode = "owner-extra" then ",""passed"":true" else "")
              & (if Mode = "owner-duplicate" then ",""scope"":""workspace""" else "") & '}');
   end Build_Receipt;

   procedure Build_Outcome is
   begin
      Outcome := To_Unbounded_String ("{""schema_version"":" & (if Mode = "operation-version" then "2" else "1"));
      Put (Outcome, "kind", "work-operation", "operation-");
      Put (Outcome, "operation_id", To_String (Expected.Native.Operation_Id), "operation-");
      Put (Outcome, "project_identity", To_String (Expected.Native.Project_Id), "operation-");
      Put (Outcome, "source_fingerprint", To_String (Expected.Native.Source_Fingerprint), "operation-");
      Put (Outcome, "task_id", To_String (Expected.Native.Task_Id), "operation-");
      Put (Outcome, "task_revision", To_String (Expected.Native.Task_Revision), "operation-");
      Put (Outcome, "effective_task_revision", "effective-revision");
      Put (Outcome, "execution_policy", To_String (Expected.Native.Execution_Policy), "operation-");
      Put (Outcome, "execution_generation", Number (Expected.Native.Generation), "operation-");
      Put (Outcome, "execution_state", (if Mode = "operation-state" then "completed" else "awaiting_integration"));
      Put (Outcome, "native_task_state", "running");
      Put (Outcome, "core_state", "working");
      Put (Outcome, "workspace_id", To_String (Expected.Native.Workspace_Id), "operation-");
      Put (Outcome, "workspace_state", "active");
      Put (Outcome, "result", "verification passed");
      Put (Outcome, "audit_reference", "native-operation-evidence");
      Append (Outcome, ",""ready"":false}");
   end Build_Outcome;

   procedure Emit is
   begin
      Payload := To_Unbounded_String ("{""schema_version"":" & (if Mode = "version" then "2" else "1"));
      Put (Payload, "kind", "native-candidate-verification-evidence-v1");
      Put (Payload, "candidate_id", To_String (Expected.Candidate_Id), "wrapper-");
      Put (Payload, "verification_id", Ada.Command_Line.Argument (6), "wrapper-");
      Put (Payload, "operation_id", To_String (Expected.Native.Operation_Id), "wrapper-");
      Put (Payload, "receipt_sha256",
           (if Mode = "receipt-hash" then Digest
            else GNAT.SHA256.Digest ("native-candidate-verification-v1" & ASCII.NUL & To_String (Receipt))));
      Put (Payload, "receipt", (if Mode = "receipt-empty" then "" else To_String (Receipt)));
      Put (Payload, "operation_outcome", To_String (Outcome));
      Append (Payload, (if Mode = "extra" then ",""unknown"":true" else "") & '}');
      Ada.Text_IO.Put_Line (To_String (Payload));
      if Mode = "negative" then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (6)); end if;
   end Emit;

begin
   pragma Assert (Ada.Command_Line.Argument_Count = 10);
   pragma Assert (Ada.Command_Line.Argument (1) = "--project" and then Ada.Command_Line.Argument (2) = "/project");
   pragma Assert (Ada.Command_Line.Argument (3) = "--candidate"
                  and then Ada.Command_Line.Argument (5) = "--verification"
                  and then Ada.Command_Line.Argument (7) = "--operation"
                  and then Ada.Command_Line.Argument (9) = "--format" and then Ada.Command_Line.Argument (10) = "json");
   C.Decode (Read ("expected-candidate.json"), Expected, Status);
   pragma Assert (Status.Kind = Quality_Manager.Results.Success);
   pragma Assert (Ada.Command_Line.Argument (4) = To_String (Expected.Candidate_Id)
                  and then Ada.Command_Line.Argument (8) = To_String (Expected.Native.Operation_Id));
   Mode := To_Unbounded_String (Read ("mode.txt"));
   declare
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, "called.txt");
      Ada.Text_IO.Put (File, "called");
      Ada.Text_IO.Close (File);
   end;
   if Mode = "empty" then return;
   elsif Mode = "malformed" then Ada.Text_IO.Put ("{"); return;
   elsif Mode = "slow" then delay 1.2;
   end if;
   Build_Receipt;
   Build_Outcome;
   Emit;
end QM_Candidate_Checks_Fixture;
