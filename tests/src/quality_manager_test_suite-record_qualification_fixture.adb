separate (Quality_Manager_Test_Suite)
procedure Record_Qualification_Fixture
  (Store : in out Quality_Manager.Storage.Store; Value : in out Quality_Manager.Candidates.Evidence;
   Owner : String; Fence, Now : Interfaces.Unsigned_64;
   Result : out Quality_Manager.Results.Operation_Result) is
   --  Explicitly simulated independent owner witnesses for lifecycle component tests only.
   package Q renames Quality_Manager.Qualification;
   Packet : Q.Request;
   Work : Quality_Manager.Storage.Schema.Work_Item;
   Lease : Quality_Manager.Storage.Stored_Entity;
   Id : Unbounded_String;
begin
   Quality_Manager.Storage.Decoding.Read_Work (Store, To_String (Value.Work_Id), Work, Result);
   if Result.Kind /= Quality_Manager.Results.Success then return; end if;
   Packet.Candidate := Value;
   Packet.Candidate.Qualification_Digest := Null_Unbounded_String;
   Packet.Policy_Digest := To_Unbounded_String (Q.Policy_Binding
     (To_String (Work.Effective_Policy_Digest), To_String (Work.Protection_Policy_Digest)));
   Packet.Lease_Resource := To_Unbounded_String ("project-execution:" & Quality_Manager.Identities.Canonical_Digest
     ([Quality_Manager.Identities.Text_Value (To_String (Work.Project.Quality_Database_Id)),
       Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Work.Project.Quality_Project_Id)),
       Quality_Manager.Identities.Text_Value (To_String (Work.Project.Canonical_Path))]));
   Packet.Lease_Owner := To_Unbounded_String (Owner);
   Packet.Lease_Generation := Fence;
   Packet.Checked_At := Now;
   Quality_Manager.Storage.Read (Store, "lease:" & To_String (Packet.Lease_Resource), Lease, Result);
   if Result.Kind /= Quality_Manager.Results.Success then return; end if;
   Packet.Valid_Until := Interfaces.Unsigned_64'Value (To_String (Lease.Payload));
   for Gate in Q.Gate_Kind loop
      Packet.Gates (Gate) :=
        (Producer => Q.Expected_Producer (Gate), State => Q.Satisfied,
         Subject_Digest => To_Unbounded_String (Quality_Manager.Candidates.Qualification_Binding (Packet.Candidate)),
         Policy_Digest => Packet.Policy_Digest,
         Evidence_Id => To_Unbounded_String ("simulated-independent-owner:" & Gate'Image),
         Evidence_Digest => To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
           ([Quality_Manager.Identities.Text_Value ("simulated-independent-owner:" & Gate'Image),
             Quality_Manager.Identities.Text_Value
               (Quality_Manager.Candidates.Qualification_Binding (Packet.Candidate))])),
         Observed_At => Now, Valid_Until => Packet.Valid_Until, others => <>);
   end loop;
   Quality_Manager.Storage.Record_Qualification (Store, Q.Encode (Packet), Now, Id, Result);
   if Result.Kind = Quality_Manager.Results.Success then Value.Qualification_Digest := Id; end if;
end Record_Qualification_Fixture;
