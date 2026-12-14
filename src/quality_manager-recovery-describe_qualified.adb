with Ada.Calendar;
with Ada.Calendar.Conversions;
with GNAT.SHA256;
with Quality_Manager.Candidates;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Integration_Contexts;
with Quality_Manager.Qualification;
with Quality_Manager.Recovery_Contracts;

separate (Quality_Manager.Recovery)
procedure Describe_Qualified
  (Store : in out Quality_Manager.Storage.Store; Runner : Quality_Manager.Integrations.Runner.Adapter;
   Work_Id, Recovery_Operation, Recovery_Approval : String;
   Global_Policy, Project_Policy : Quality_Manager.Policies.Policy_Set;
   Value : out Quality_Manager.Recovery_Contexts.Context; Result : out Operation_Result) is
   package S renames Quality_Manager.Storage;
   package C renames Quality_Manager.Integration_Contracts;
   package RC renames Quality_Manager.Recovery_Contracts;
   use Quality_Manager.Identities;
   use type Interfaces.Unsigned_64;
   Work : S.Schema.Work_Item;
   Candidate : Quality_Manager.Candidates.Evidence;
   Original : Quality_Manager.Integration_Contexts.Context;
   Evidence : Quality_Manager.Integrations.Runner.Recovery_Evidence;
   Failure, Lease : S.Stored_Entity;
   Original_Payload, Application, Resource : Unbounded_String;
   Draft : Quality_Manager.Recovery_Contexts.Context;
begin
   Value := (others => <>);
   S.Decoding.Read_Work (Store, Work_Id, Work, Result);
   if Result.Kind /= Success then return; end if;
   if Work.State /= Quality_Manager.Model.Integration_Recovery then
      Result := Make_Result (Not_Ready, "work has no failed verification requiring recovery", "qm.recovery.work-state");
      return;
   end if;
   S.Read_Candidate (Store, Work_Id, Candidate, Result);
   if Result.Kind /= Success then return; end if;
   S.Read_Work_Integration_Context (Store, Work_Id, Original_Payload, Result);
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Integration_Contexts.Decode
     (To_String (Original_Payload), Original, Result, Historical => True);
   if Result.Kind /= Success then return; end if;
   S.Read_Integration_Outcome (Store, To_String (Candidate.Integration_Operation), Application, Result);
   if Result.Kind /= Success then return; end if;
   S.Read (Store, To_String (Candidate.Final_Verification), Failure, Result);
   if Result.Kind /= Success then return; end if;
   Resource := To_Unbounded_String ("project-recovery:" & Canonical_Digest
     ([Text_Value (To_String (Work.Project.Quality_Database_Id)),
       Number_Value (Interfaces.Unsigned_64 (Work.Project.Quality_Project_Id)),
       Text_Value (To_String (Work.Project.Canonical_Path))]));
   S.Read (Store, "lease:" & To_String (Resource), Lease, Result);
   if Result.Kind /= Success then return; end if;
   if Lease.Kind /= S.Lease_Record or else Lease.Generation = 0 or else Length (Lease.State) = 0
     or else Interfaces.Unsigned_64'Value (To_String (Lease.Payload)) <= Interfaces.Unsigned_64
       (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock))
   then
      Result := Make_Result
        (Authorization_Required, "draft recovery requires a live project lease", "qm.recovery.lease");
      return;
   end if;
   --  All coordinator transactions above have ended before this bounded read-only external SDK capture.
   Quality_Manager.Integrations.Runner.Read_Recovery_Evidence (Runner, Original.Native, Evidence, Result);
   if Result.Kind /= Success then return; end if;
   Draft.Work_Id := To_Unbounded_String (Work_Id);
   Draft.Recovery_Approval := To_Unbounded_String (Recovery_Approval);
   Draft.Global_Policy := Global_Policy;
   Draft.Project_Policy := Project_Policy;
   Draft.Native :=
     [RC.Configuration => Evidence.Configuration,
      RC.Coordinator_Policy => To_Unbounded_String (Quality_Manager.Qualification.Policy_Binding
        (To_String (Work.Effective_Policy_Digest), To_String (Work.Protection_Policy_Digest))),
      RC.Execution_Operation => Original.Native (C.Execution_Operation), RC.Failure_Id => Failure.Entity_Key,
      RC.Failure_SHA256 => To_Unbounded_String (GNAT.SHA256.Digest (To_String (Failure.Payload))),
      RC.Fence => To_Unbounded_String (Ada.Strings.Fixed.Trim (Lease.Generation'Image, Ada.Strings.Both)),
      RC.Generation => Original.Native (C.Generation), RC.Integrated_Source => Candidate.Integrated_Native_Source,
      RC.Integration_Operation => Original.Native (C.Integration_Operation),
      RC.Integration_Outcome_SHA256 => To_Unbounded_String (C.Outcome_Digest (To_String (Application))),
      RC.Integration_Request => To_Unbounded_String (C.Canonical_Binding (Original.Native)),
      RC.Integration_Request_SHA256 => To_Unbounded_String (C.Request_Digest (Original.Native)),
      RC.Invocation => Original.Native (C.Invocation), RC.Issuer => Evidence.Issuer,
      RC.Lease_Owner => Lease.State, RC.Lease_Resource => Resource, RC.Preimage_SHA256 => Evidence.Preimage_SHA256,
      RC.Project => Original.Native (C.Project), RC.Project_Directory => Original.Native (C.Project_Directory),
      RC.Recovery_Operation => To_Unbounded_String (Recovery_Operation), RC.Task_Id => Original.Native (C.Task_Id),
      RC.Task_Revision => Original.Native (C.Task_Revision), RC.Verifier_SHA256 => Evidence.Verifier_SHA256,
      RC.Workspace => Original.Native (C.Workspace)];
   Quality_Manager.Recovery_Contexts.Decode (Quality_Manager.Recovery_Contexts.Encode (Draft), Value, Result);
exception
   when Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result (Integrity_Error, "draft recovery evidence is incomplete", "qm.recovery.describe");
end Describe_Qualified;
