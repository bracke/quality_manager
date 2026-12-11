with Ada.Calendar;
with Ada.Calendar.Conversions;

separate (Quality_Manager_Test_Suite)
procedure Qualify_Candidate_Fixture
  (Store : in out Quality_Manager.Storage.Store; Work_Id : String) is
   --  Simulated independent upstream receipts for component tests only.
   use Quality_Manager.Model;
   use Quality_Manager.Results;
   package C renames Quality_Manager.Candidates;
   Work : Quality_Manager.Storage.Schema.Work_Item;
   Value : C.Evidence;
   Row, Lease : Quality_Manager.Storage.Stored_Entity;
   Result : Operation_Result;
   Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
   Fence : Interfaces.Unsigned_64;
   Owner : Unbounded_String;
   Resource : Unbounded_String;

   function Digest (Label : String) return Unbounded_String is
     (To_Unbounded_String (Quality_Manager.Identities.Canonical_Digest
       ([Quality_Manager.Identities.Text_Value (Work_Id), Quality_Manager.Identities.Text_Value (Label)])));

   procedure Advance (From, Target : Work_State) is
   begin
      Quality_Manager.Storage.Read (Store, Work_Id, Row, Result);
      Assert (Result.Kind = Success, "candidate fixture reads exact work generation");
      Quality_Manager.Storage.Advance_Candidate
        (Store, Value, From, Target, Row.Generation, To_String (Owner), Fence, Now,
         "simulated independent candidate qualification", Result);
      Assert (Result.Kind = Success, "candidate fixture " & Target'Image & ": " & Message (Result));
   end Advance;
begin
   Quality_Manager.Storage.Decoding.Read_Work (Store, Work_Id, Work, Result);
   Assert (Result.Kind = Success and then Work.State = Awaiting_Candidate, "fixture requires ended candidate work");
   Quality_Manager.Storage.Read_Candidate (Store, Work_Id, Value, Result);
   Assert (Result.Kind = Success, "fixture uses the actual retained native execution");
   Resource := To_Unbounded_String ("project-execution:" & Quality_Manager.Identities.Canonical_Digest
     ([Quality_Manager.Identities.Text_Value (To_String (Work.Project.Quality_Database_Id)),
       Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Work.Project.Quality_Project_Id)),
       Quality_Manager.Identities.Text_Value (To_String (Work.Project.Canonical_Path))]));
   Quality_Manager.Storage.Read (Store, "lease:" & To_String (Resource), Lease, Result);
   Assert (Result.Kind = Success, "fixture retains the execution fence");
   Fence := Lease.Generation;
   Owner := Lease.State;
   Quality_Manager.Storage.Renew_Exclusive_Lease
     (Store, To_String (Resource), To_String (Owner), Fence, Now, Now + 3_600, Result);
   Assert (Result.Kind = Success, "fixture qualification retains active ownership");
   Value.Candidate_Id := Digest ("candidate");
   Value.Manifest_Digest := Digest ("manifest");
   Value.Request_Digest := Digest ("request");
   Value.Candidate_Source := To_Unbounded_String ("integrated-source");
   Advance (Awaiting_Candidate, Candidate_Assessing);
   Value.Assessment_Run := 3;
   Advance (Candidate_Assessing, Candidate_Verifying);
   Value.Preliminary_Report := To_Unbounded_String
     ("preliminary-candidate-sha256-v1:" & To_String (Digest ("preliminary")));
   Value.Target_Satisfied := True;
   Value.Qualification_Digest := Digest ("qualification");
   Quality_Manager.Storage.Put
     (Store, (Kind => Quality_Manager.Storage.Verification_Record,
              Entity_Key => To_Unbounded_String ("candidate-qualification:" & To_String (Value.Qualification_Digest)),
              State => To_Unbounded_String ("candidate-qualified-v1"),
              Payload => To_Unbounded_String (C.Qualification_Binding (Value)),
              Terminal => True, Generation => 1, others => <>), Result);
   Assert (Result.Kind = Success, "fixture independent qualification receipt retained");
   Advance (Candidate_Verifying, Candidate_Qualified);
   Advance (Candidate_Qualified, Awaiting_Integration);
end Qualify_Candidate_Fixture;
