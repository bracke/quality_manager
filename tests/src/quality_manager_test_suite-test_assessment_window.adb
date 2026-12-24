with Ada.Calendar;
with Ada.Calendar.Conversions;

separate (Quality_Manager_Test_Suite)
procedure Test_Assessment_Window (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package S renames Quality_Manager.Storage;
   package Id renames Quality_Manager.Identities;
   use Quality_Manager.Results;
   use type Interfaces.Unsigned_64;
   Path : constant String := "/tmp/qm-assessment-window.database";
   Project : constant Id.Project_Key := (To_Unbounded_String ("store"), 3, To_Unbounded_String ("/project"));
   Work : constant String := "work:window";
   Op : constant Id.Operation_Id := Id.Operation_Identity ("maintenance-assessment", Work);
   Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
     (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
   Store : S.Store;
   Lease : S.Assessment_Lease := (To_Unbounded_String ("assessment"), 0, 900);
   Status : Operation_Result;
   Calls : Natural := 0;
   Successor : Interfaces.Unsigned_64 := 0;
   Project_Key : constant String := S.Project_Record_Key (Project);
   Resource : constant String := "project-execution:" & Project_Key (Project_Key'Last - 63 .. Project_Key'Last);
   Valid : Boolean := False;
   procedure Producer is
      Peer : S.Store;
      Local : Operation_Result;
      Claim, Other, Collision : Interfaces.Unsigned_64 := 0;
      Key : constant String := S.Project_Record_Key (Project);
      Digest : constant String := Key (Key'Last - 63 .. Key'Last);
   begin
      Calls := Calls + 1;
      Valid := False;
      S.Open (Peer, Path, True, Local, Require_Existing => True);
      if Local.Kind /= Success then return; end if;
      S.Acquire_Exclusive_Lease (Peer, "active-coordinator", "other", Now, Now + 300, Claim, Local);
      if Local.Kind /= Success then return; end if;
      S.Acquire_Exclusive_Lease (Peer, "project-execution:" & Digest, "other", Now, Now + 300, Collision, Local);
      if Local.Kind /= Authorization_Required then return; end if;
      S.Acquire_Exclusive_Lease (Peer, "project-integration:" & Digest, "other", Now, Now + 300, Collision, Local);
      if Local.Kind /= Authorization_Required then return; end if;
      S.Acquire_Exclusive_Lease (Peer, "project-execution:other", "other", Now, Now + 300, Other, Local);
      if Local.Kind /= Success then return; end if;
      S.Release_Lease (Peer, "project-execution:other", "other", Other, Local);
      if Calls = 3 then
         --  Simulate recovery replacing the original generation mid-call.
         S.Acquire_Exclusive_Lease (Peer, Resource, "successor", Now + 1_000, Now + 2_000, Successor, Local);
         if Local.Kind /= Success then return; end if;
      elsif Calls = 4 then
         S.Advance_Operation (Peer, Op, Quality_Manager.Journal.Invoking, Quality_Manager.Journal.Reconciling,
                              "assessment:1", "competing receipt", Local);
         if Local.Kind /= Success then return; end if;
      end if;
      S.Release_Lease (Peer, "active-coordinator", "other", Claim, Local);
      if Local.Kind /= Success then return; end if;
      S.Close (Peer, Local);
      Valid := Local.Kind = Success;
      if Calls = 2 then raise Program_Error with "simulated producer failure"; end if;
   end Producer;
begin
   if Ada.Directories.Exists (Path) then Ada.Directories.Delete_File (Path); end if;
   S.Open (Store, Path, True, Status);
   Assert (Status.Kind = Success, "create assessment store");
   S.Records.Save (Store, S.Schema.Project'(Key => Project, others => <>), Status);
   Assert (Status.Kind = Success, "save enrolled project");
   S.Records.Save (Store, S.Schema.Work_Item'
     (Work_Id => To_Unbounded_String (Work), Project => Project, Origin => Quality_Manager.Model.Maintenance,
      Global_Remediation => To_Unbounded_String ("assessment:window"), State => Quality_Manager.Model.Executing,
      Finding_Identities => To_Unbounded_String ("__assessment__"), others => <>), Status);
   Assert (Status.Kind = Success, "save work");
   S.Prepare_Operation (Store, Op, "authoritative-assessment-v2", "intent", "pending", Status);
   Assert (Status.Kind = Success, "save intent");
   S.Advance_Operation (Store, Op, Quality_Manager.Journal.Prepared, Quality_Manager.Journal.Invoking,
                        "pending", "", Status);
   Assert (Status.Kind = Success, "invoke producer");
   S.Acquire_Exclusive_Lease (Store, "active-coordinator", "assessment", Now, Now + 900, Lease.Generation, Status);
   Assert (Status.Kind = Success, "coordinator reservation");
   for Iteration in 1 .. 4 loop
      S.With_Assessment_Reservation (Store, Project, Work, Op, Lease, Producer'Access, Status);
      Assert (Valid and then Calls = Iteration and then Lease.Generation > 0 and then S.Is_Open (Store),
              "handoff" & Iteration'Image & " " & Message (Status));
      Assert (Status.Kind = (case Iteration is
                when 1 => Success, when 2 => Interrupted, when 3 => Authorization_Required, when 4 => Stale_Evidence),
              "producer return" & Iteration'Image & " " & Message (Status));
      if Iteration = 3 then
         S.Renew_Exclusive_Lease (Store, Resource, "successor", Successor, Now, Now + 2_001, Status);
         Assert (Status.Kind = Success, "cleanup must not release the successor's fence");
         S.Release_Lease (Store, Resource, "successor", Successor, Status);
         Assert (Status.Kind = Success, "release successor");
      end if;
   end loop;
   S.With_Assessment_Reservation (Store, Project, Work, Op, Lease, Producer'Access, Status);
   Assert (Status.Kind /= Success and then Calls = 4, "changed journal must prevent invocation");
   S.Release_Lease (Store, "active-coordinator", "assessment", Lease.Generation, Status);
   Assert (Status.Kind = Success, "release reacquired lease");
   S.Close (Store, Status);
end Test_Assessment_Window;
