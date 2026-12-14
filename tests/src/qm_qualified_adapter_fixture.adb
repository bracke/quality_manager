with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Dispatch;
with Quality_Manager.Identities;
with Quality_Manager.Integration_Authority;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Policies;
with Quality_Manager.Qualification;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Records;
with Quality_Manager.Storage.Schema;
with QM_Qualified_Integration_Fixture;

package body QM_Qualified_Adapter_Fixture is
   package C renames Quality_Manager.Integration_Contracts;
   package P renames Quality_Manager.Policies;
   package R renames Quality_Manager.Protection;
   package Q renames Quality_Manager.Qualification;
   package S renames Quality_Manager.Storage;
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;

   function Image (Value : Interfaces.Unsigned_64) return Unbounded_String is
     (To_Unbounded_String (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Both)));
   function Digest (Label : String) return Unbounded_String is
     (To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
       ([Quality_Manager.Identities.Text_Value (Label)])));
   function Path (Operation : String) return String is ("/tmp/qm-qualified-integration-" & Operation);

   procedure Write (Path, Value : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Value);
      Ada.Text_IO.Close (File);
   end Write;

   function Read (Path : String) return String is
      File : Ada.Text_IO.File_Type;
      Value : Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (File) loop Append (Value, Ada.Text_IO.Get_Line (File)); end loop;
      Ada.Text_IO.Close (File);
      return To_String (Value);
   end Read;

   procedure Qualify
     (Store : in out S.Store; Value : in out Quality_Manager.Candidates.Evidence;
      Owner : Unbounded_String; Fence, Now : Interfaces.Unsigned_64;
      Context : out Quality_Manager.Integration_Contexts.Context; Result : out Operation_Result;
      Original, Proposed : R.Inventory := (others => <>)) is
      Work : S.Schema.Work_Item;
      Decision : R.Decision;
      Packet : Q.Request;
      Lease : S.Stored_Entity;
      Id : Unbounded_String;

      procedure Grant (Name, Action, Content : String) is
         Approval : constant S.Schema.Approval :=
           (Approval_Id => To_Unbounded_String (Name), Project => Work.Project,
            Plan_Id => Work.Improve_Plan_Id, Plan_Revision => Positive (Work.Improve_Revision),
            Content_Digest => To_Unbounded_String (Content), Authorized_Action => To_Unbounded_String (Action),
            Policy_Digest => Decision.Policy_Digest, Approver => To_Unbounded_String ("operator:component-fixture"),
            Created_At => Now, Expires_At => Now + 3_600);
      begin
         S.Records.Save (Store, Approval, Result);
      end Grant;
   begin
      Context := (others => <>);
      S.Decoding.Read_Work (Store, To_String (Value.Work_Id), Work, Result);
      if Result.Kind /= Success then return; end if;
      Context.Work_Id := Work.Work_Id;
      Context.Global_Policy := P.Initial_Maximum;
      Context.Project_Policy := P.Initial_Maximum;
      Context.Baseline :=
        (Source_Identity => Work.Planned_Source_Fingerprint,
         Manifest_Digest => Digest ("simulated baseline"), Version => 2, others => <>);
      Context.Baseline.Files.Append
        (R.File_Entry'(Path => To_Unbounded_String ("src/fixture.adb"), SHA256 => Digest ("original"), Size => 1,
                       Executable => False, Kind => R.Regular_File, Executable_Bits => 0));
      Context.Proposed := Context.Baseline;
      Context.Proposed.Source_Identity := Value.Candidate_Source;
      Context.Proposed.Manifest_Digest := Value.Manifest_Digest;
      Context.Proposed.Files.Replace_Element
        (1, (To_Unbounded_String ("src/fixture.adb"), Digest ("changed"), 2, False, R.Regular_File, 0));
      if not Original.Files.Is_Empty then
         Context.Baseline := Original;
         Context.Proposed := Proposed;
      end if;
      R.Assess (Work, Value, Context.Baseline, Context.Proposed,
                Context.Global_Policy, Context.Project_Policy, Decision, Result);
      if Result.Kind /= Success then return; end if;
      for Action in P.Action_Kind loop
         if Decision.Required (Action) then
            Context.Grants (Action) := Digest (S.Identity (Store) & To_String (Work.Work_Id) & Action'Image);
            Grant (To_String (Context.Grants (Action)), R.Action_Name (Action), To_String (Decision.Request_Digest));
            if Result.Kind /= Success then return; end if;
         end if;
      end loop;
      R.Decide_Observed (Store, To_String (Work.Work_Id), Value, Context.Baseline, Context.Proposed,
                         Context.Global_Policy, Context.Project_Policy, Context.Grants, Now, Decision, Result);
      if Result.Kind /= Success then return; end if;
      Packet.Candidate := Value;
      Packet.Policy_Digest := To_Unbounded_String (Q.Policy_Binding
        (To_String (Work.Effective_Policy_Digest), To_String (Work.Protection_Policy_Digest)));
      Packet.Lease_Resource := To_Unbounded_String ("project-execution:" & Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Work.Project.Quality_Database_Id)),
          Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Work.Project.Quality_Project_Id)),
          Quality_Manager.Identities.Text_Value (To_String (Work.Project.Canonical_Path))]));
      S.Read (Store, "lease:" & To_String (Packet.Lease_Resource), Lease, Result);
      if Result.Kind /= Success then return; end if;
      Packet.Lease_Owner := Owner;
      Packet.Lease_Generation := Fence;
      Packet.Checked_At := Decision.Checked_At;
      Packet.Valid_Until := Interfaces.Unsigned_64'Value (To_String (Lease.Payload));
      for Gate in Q.Gate_Kind loop
         Packet.Gates (Gate) :=
           (Producer => Q.Expected_Producer (Gate), State => Q.Satisfied,
            Subject_Digest => To_Unbounded_String (Quality_Manager.Candidates.Qualification_Binding (Value)),
            Policy_Digest => Packet.Policy_Digest, Evidence_Id => To_Unbounded_String ("simulated-owner:" & Gate'Image),
            Evidence_Digest => Digest ("simulated-owner:" & Gate'Image), Observed_At => Packet.Checked_At,
            Valid_Until => Packet.Valid_Until, others => <>);
      end loop;
      Packet.Gates (Q.Protection).Evidence_Id := Decision.Request_Digest;
      Packet.Gates (Q.Protection).Evidence_Digest := Decision.Evidence_Digest;
      S.Record_Qualification (Store, Q.Encode (Packet), Now, Id, Result);
      if Result.Kind /= Success then return; end if;
      Value.Qualification_Digest := Id;
      Context.Native :=
        [C.Baseline => Value.Native.Source_Fingerprint, C.Candidate => Value.Candidate_Id,
         C.Coordinator_Policy => Packet.Policy_Digest, C.Execution_Operation => Value.Native.Operation_Id,
         C.Execution_Policy => Value.Native.Execution_Policy, C.Fence => Image (Fence),
         C.Generation => Image (Value.Native.Generation), C.Integration_Operation => To_Unbounded_String
           (Quality_Manager.Dispatch.Operation_Name (Quality_Manager.Identities.Operation_Identity
             ("qualified-integration-fixture", S.Identity (Store) & To_String (Work.Work_Id) & To_String (Id)))),
         C.Invocation => Value.Native.Invocation_Id, C.Issuer => To_Unbounded_String ("simulated-native-authority"),
         C.Lease_Owner => Owner, C.Lease_Resource => Packet.Lease_Resource,
         C.Original_Source_SHA256 => Context.Baseline.Manifest_Digest, C.Project => Value.Native.Project_Id,
         C.Project_Directory => Work.Project.Canonical_Path, C.Qualification => Id,
         C.Qualification_SHA256 => To_Unbounded_String (GNAT.SHA256.Digest (Q.Encode (Packet))),
         C.Task_Id => Value.Native.Task_Id, C.Task_Revision => Value.Native.Task_Revision,
         C.Verifier_SHA256 => Digest ("explicitly simulated native verifier"), C.Workspace => Value.Native.Workspace_Id,
         C.Workspace_Directory => Work.Project.Canonical_Path & "/.model_runner/workspaces/"
           & Value.Native.Workspace_Id];
      Context.Integration_Approval := Digest (S.Identity (Store) & To_String (Work.Work_Id) & "integration");
      Grant (To_String (Context.Integration_Approval), "qualified-integration-v1", C.Request_Digest (Context.Native));
   end Qualify;

   procedure Prepare
     (Store : in out S.Store; Context : Quality_Manager.Integration_Contexts.Context;
      Now : Interfaces.Unsigned_64; Result : out Operation_Result) is
      Prefix : constant String := Path (To_String (Context.Native (C.Integration_Operation)));
   begin
      S.Prepare_Qualified_Integration (Store, Quality_Manager.Integration_Contexts.Encode (Context), Now, Result);
      if Result.Kind /= Success then return; end if;
      Write (Prefix & ".context.json", Quality_Manager.Integration_Contexts.Encode (Context));
      Write (Prefix & ".database.txt", S.Location (Store));
   end Prepare;

   procedure Handle (Done : out Boolean) is separate;
end QM_Qualified_Adapter_Fixture;
