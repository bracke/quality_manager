with QM_Storage_Faults;

separate (Quality_Manager_Test_Suite.Test_Candidate_Progress)
procedure Test_Qualification_Storage is
   package Q renames Quality_Manager.Qualification;
   Original, Packet : Q.Request;
   Payload, Original_Payload, Id, Saved : Unbounded_String;
   Original_Id : constant Unbounded_String := Value.Qualification_Digest;
   Evidence_Rows, Rows_After : Quality_Manager.Storage.Entity_Vectors.Vector;

   procedure Rebind_Subject is
   begin
      for Gate in Q.Gate_Kind loop
         Packet.Gates (Gate).Subject_Digest := To_Unbounded_String (C.Qualification_Binding (Packet.Candidate));
      end loop;
   end Rebind_Subject;

   procedure Record_Packet (Expected : Result_Kind := Success) is
   begin
      Quality_Manager.Storage.Record_Qualification (Store, Q.Encode (Packet), Now + 3, Id, Result);
      Assert (Result.Kind = Expected, "qualification persistence: " & Result.Kind'Image & " " & Message (Result));
      if Expected /= Success then
         Assert (Length (Id) = 0, "refused qualification publishes no evidence identity");
      end if;
   end Record_Packet;

   procedure Original_Is_Intact is
   begin
      Quality_Manager.Storage.Read_Qualification (Store, To_String (Original_Id), Payload, Result);
      Assert (Result.Kind = Success and then Payload = Original_Payload,
              "unrelated complete qualification survives refusal or corruption byte-for-byte");
   end Original_Is_Intact;

   procedure Reopen is
   begin
      Quality_Manager.Storage.Open (Store, Path, True, Result);
      Assert (Result.Kind = Success, "qualification store reopens through recovery");
   end Reopen;

   procedure Corrupt_And_Restore (Key : String; Column : Natural; Bytes : String) is
   begin
      Quality_Manager.Storage.Close (Store, Result);
      Saved := To_Unbounded_String (QM_Storage_Faults.Replace (Path, Key, Column, Bytes));
      Reopen;
      Quality_Manager.Storage.Read_Qualification (Store, To_String (Id), Payload, Result);
      Assert (Result.Kind = Integrity_Error and then Length (Payload) = 0, "changed qualification evidence is refused");
      Original_Is_Intact;
      Quality_Manager.Storage.Close (Store, Result);
      declare
         Ignored : constant String := QM_Storage_Faults.Replace (Path, Key, Column, To_String (Saved));
         pragma Unreferenced (Ignored);
      begin null; end;
      Reopen;
   end Corrupt_And_Restore;
begin
   Quality_Manager.Storage.Read_Qualification (Store, To_String (Original_Id), Original_Payload, Result);
   Assert (Result.Kind = Success, "complete immutable qualification resolves independently of work progress");
   Q.Decode (To_String (Original_Payload), Original, Result);
   Assert (Result.Kind = Success, "stored complete predicate is independently inspectable");
   Packet := Original;
   Record_Packet;
   Assert (Id = Original_Id, "exact durable qualification replay preserves its original identity");
   Quality_Manager.Storage.List (Store, Quality_Manager.Storage.Event_Record, Evidence_Rows, 10_000, Result);
   Assert (Result.Kind = Success, "capture qualification history before denied requests");
   Packet.Gates (Q.Impact).State := Q.Unresolved; Record_Packet (Not_Ready); Packet := Original;
   Packet.Gates (Q.Native).State := Q.Rejected; Record_Packet (Negative_Result); Packet := Original;
   Packet.Lease_Generation := Fence + 1; Record_Packet (Authorization_Required); Packet := Original;
   Packet.Lease_Owner := To_Unbounded_String ("another-owner");
   Record_Packet (Authorization_Required); Packet := Original;
   Packet.Lease_Resource := To_Unbounded_String ("another-resource");
   Record_Packet (Authorization_Required); Packet := Original;
   Packet.Valid_Until := Original.Valid_Until + 1; Record_Packet (Authorization_Required); Packet := Original;
   Packet.Policy_Digest := To_Unbounded_String (Q.Policy_Binding ("different-policy"));
   for Gate in Q.Gate_Kind loop Packet.Gates (Gate).Policy_Digest := Packet.Policy_Digest; end loop;
   Record_Packet (Stale_Evidence); Packet := Original;
   Packet.Candidate.Manifest_Digest := Digest ("replacement-manifest"); Rebind_Subject;
   Record_Packet (Stale_Evidence); Packet := Original;
   Packet.Candidate.Native.Project_Id := To_Unbounded_String ([1 .. 1_024 => 'p']);
   Packet.Candidate.Native.Task_Id := To_Unbounded_String ([1 .. 1_024 => 't']);
   Packet.Candidate.Native.Task_Revision := To_Unbounded_String ([1 .. 1_024 => 'r']);
   Packet.Candidate.Native.Operation_Id := To_Unbounded_String ([1 .. 1_024 => 'o']);
   Packet.Candidate.Native.Execution_Policy := To_Unbounded_String ([1 .. 1_024 => 'e']);
   Packet.Candidate.Native.Workspace_Id := To_Unbounded_String ([1 .. 1_024 => 'w']);
   Packet.Candidate.Native.Invocation_Id := To_Unbounded_String ([1 .. 1_024 => 'i']);
   for Gate in Q.Gate_Kind loop
      Packet.Gates (Gate).Evidence_Id := To_Unbounded_String ([1 .. 1_024 => 'x']);
   end loop;
   Rebind_Subject;
   Record_Packet (Resource_Limit); Packet := Original;
   Packet.Checked_At := Now - 100;
   Packet.Valid_Until := Now - 1;
   for Gate in Q.Gate_Kind loop
      Packet.Gates (Gate).Observed_At := Packet.Checked_At;
      Packet.Gates (Gate).Valid_Until := Packet.Valid_Until;
   end loop;
   Quality_Manager.Storage.Record_Qualification (Store, Q.Encode (Packet), Now - 50, Id, Result);
   Assert (Result.Kind = Stale_Evidence and then Length (Id) = 0,
           "producer clock prevents backdated qualification publication");
   Packet := Original;
   Quality_Manager.Storage.Put_Current
     (Store, (Kind => Quality_Manager.Storage.Cycle_Record,
              Entity_Key => To_Unbounded_String ("qualification-evidence:forged"), others => <>), Result);
   Assert (Result.Kind = Authorization_Required, "mutable record kinds cannot bypass the reserved evidence namespace");
   Quality_Manager.Storage.List (Store, Quality_Manager.Storage.Event_Record, Rows_After, 10_000, Result);
   Assert (Result.Kind = Success and then Natural (Rows_After.Length) = Natural (Evidence_Rows.Length),
           "denied qualifications preserve append-only history");
   Original_Is_Intact;
   Packet.Checked_At := Now + 1;
   declare
      Collision : constant String := "qualification-evidence:" & Q.Request_Digest (Packet) & ":payload:2";
   begin
      Quality_Manager.Storage.Close (Store, Result);
      QM_Storage_Faults.Inject_Chunk (Path, Collision);
      Reopen;
      Record_Packet (Integrity_Error);
      Quality_Manager.Storage.Read (Store, "candidate-qualification:" & Q.Request_Digest (Packet), Row, Result);
      Assert (Result.Kind = Not_Found, "partial qualification publication rolls back its passing receipt");
      Quality_Manager.Storage.Read
        (Store, "qualification-evidence:" & Q.Request_Digest (Packet) & ":payload:1", Row, Result);
      Assert (Result.Kind = Not_Found, "partial publication rolls back earlier evidence chunks");
      Original_Is_Intact;
      Quality_Manager.Storage.Close (Store, Result);
      QM_Storage_Faults.Delete (Path, Collision);
      Reopen;
   end;
   Record_Packet;
   Assert (To_String (Id) = Q.Request_Digest (Packet), "same request reconciles after atomic publication failure");
   Corrupt_And_Restore ("qualification-evidence:" & To_String (Id) & ":payload:1", 4, "zz");
   Corrupt_And_Restore ("qualification-evidence:" & To_String (Id), 3, "unknown-contract");
   Corrupt_And_Restore ("candidate-qualification:" & To_String (Id), 4, "another-subject");
   Quality_Manager.Storage.Close (Store, Result);
   Reopen;
   Quality_Manager.Storage.Read_Qualification (Store, To_String (Id), Payload, Result);
   Assert (Result.Kind = Success and then To_String (Payload) = Q.Encode (Packet),
           "reopen recovers every complete qualification reference");
   Packet := Original;
   Packet.Checked_At := Now + 2;
   Quality_Manager.Storage.List (Store, Quality_Manager.Storage.Event_Record, Evidence_Rows, 10_000, Result);
   Assert (Result.Kind = Success, "capture history before concurrent exact qualification replay");
   declare
      protected Outcomes is
         procedure Record_Result (Status : Operation_Result);
         function Valid return Boolean;
      private
         Passed : Natural := 0;
      end Outcomes;
      protected body Outcomes is
         procedure Record_Result (Status : Operation_Result) is
         begin
            if Status.Kind = Success then Passed := Passed + 1; end if;
         end Record_Result;
         function Valid return Boolean is (Passed = 2);
      end Outcomes;
      task type Writer;
      task body Writer is
         Written : Unbounded_String;
         Status : Operation_Result;
      begin
         Quality_Manager.Storage.Record_Qualification (Store, Q.Encode (Packet), Now + 3, Written, Status);
         Outcomes.Record_Result (Status);
      end Writer;
   begin
      declare
         First, Second : Writer;
      begin null; end;
      Assert (Outcomes.Valid, "concurrent exact qualification writers both adopt the same complete evidence");
   end;
   Quality_Manager.Storage.List (Store, Quality_Manager.Storage.Event_Record, Rows_After, 10_000, Result);
   Assert (Result.Kind = Success and then Natural (Rows_After.Length) = Natural (Evidence_Rows.Length) + 1,
           "concurrent replay commits exactly one complete qualification event");
   Packet := Original;
   Packet.Gates (Q.Native).Valid_Until := Now + 1_800;
   Record_Packet;
   declare
      Short_Lived : C.Evidence := Value;
   begin
      Short_Lived.Qualification_Digest := Id;
      Quality_Manager.Storage.Advance_Candidate
        (Store, Short_Lived, Candidate_Verifying, Candidate_Qualified, Generation,
         "candidate-owner", Fence, Now + 1_800, "candidate progress", Result);
      Assert (Result.Kind = Stale_Evidence, "expired independent gate blocks qualification before state mutation");
   end;
   Quality_Manager.Storage.Read_Qualification (Store, To_String (Id), Payload, Result);
   Assert (Result.Kind = Success, "historical evidence inspection grants no renewed authorization window");
   Original_Is_Intact;
end Test_Qualification_Storage;
