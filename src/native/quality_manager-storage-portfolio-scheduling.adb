with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;

package body Quality_Manager.Storage.Portfolio.Scheduling is
   package A renames Algorithms;
   use type Interfaces.Unsigned_64;
   use type Results.Result_Kind;
   use type AQ.Scope;
   use type Model.Work_State;
   function S (V : Text) return String renames To_String;
   function U (V : String) return Text renames To_Unbounded_String;

   function Resource (Project : Identities.Project_Key) return String is
     ("project-execution:" & Identities.Canonical_Digest
        ([Identities.Text_Value (S (Project.Quality_Database_Id)),
          Identities.Number_Value (Interfaces.Unsigned_64 (Project.Quality_Project_Id)),
          Identities.Text_Value (S (Project.Canonical_Path))]));

   function Resources (Snapshot : Graph; Producer : Identities.Project_Key) return A.Keys.Set is
      View : constant A.Analysis := A.Analyze (Snapshot);
      Roots, Inputs, Keys : A.Keys.Set;
      Found : Boolean := False;
   begin
      for Node of Snapshot.Nodes loop
         if Identities.Equal (Producer, Node.Project) then
            Found := Found or Node.Source.Context = AQ.Production;
            Roots.Include (A.Key (Node));
            Roots.Union (A.Lookup (View, A.Key (Node), True, True));
         end if;
      end loop;
      if not Found then raise Unavailable; end if;
      Inputs := Roots;
      for Id of Roots loop
         Inputs.Union (A.Lookup (View, Id, True, False));
      end loop;
      for Node of Snapshot.Nodes loop
         if Inputs.Contains (A.Key (Node)) then Keys.Include (Resource (Node.Project)); end if;
      end loop;
      return Keys;
   end Resources;

   function Fence (Held : Reservation) return Interfaces.Unsigned_64 is
     (if Held.Keys.Is_Empty then 0 else Held.Keys.Element (S (Held.Primary)));

   function Work_Id (Held : Reservation) return String is (S (Held.Job));

   procedure Release (Item : in out Store; Held : in out Reservation; Result : out Results.Operation_Result) is
   begin
      if Held.Coordinator /= Identity (Item) then
         Result := Results.Make_Result (Results.Invalid_Request, "different portfolio coordinator");
         return;
      end if;
      if Held.Borrowed_Primary then Held.Keys.Exclude (S (Held.Primary)); end if;
      if Held.Borrowed_Primary and then Held.Keys.Is_Empty then
         Result := Results.Make_Result (Results.Success);
      else
         Portfolio_Leases (Item, Relinquish, Held.Generation, S (Held.Owner), 0, Held.Keys, Result);
      end if;
      if Result.Kind = Results.Success then Held := (others => <>); end if;
   end Release;

   procedure Acquire
     (Item : in out Store; Generation : Positive; Database_Path, Work, Owner : String;
      Expires : Interfaces.Unsigned_64; Queued : Boolean;
      Held : out Reservation; Result : out Results.Operation_Result;
      Original_Fence : Interfaces.Unsigned_64 := 0) is
      Job : Schema.Work_Item;
      Head : Graph;
      Pending : Reservation;
      Status : Results.Operation_Result;
      Claimed : Boolean := False;
   begin
      Held := (others => <>);
      Decoding.Read_Work (Item, Work, Job, Result);
      if Result.Kind /= Results.Success then return; end if;
      if Job.Work_Id /= Work or else (if Queued then Job.State /= Model.Queued
                                     else Job.State /= Model.Candidate_Verifying)
      then raise Unavailable; end if;
      Head := Read (Item, Generation, S (Job.Project.Quality_Database_Id));
      Pending := (Head.Coordinator, Job.Work_Id, U (Owner), U (Resource (Job.Project)), Generation,
                  Queued, Original_Fence > 0, Fences.Empty_Map);
      for Key of Resources (Head, Job.Project) loop Pending.Keys.Insert (Key, 0); end loop;
      if Original_Fence > 0 then
         declare
            Evidence : Candidates.Evidence;
            Receipt : aliased Candidate_Fence;
         begin
            Read_Candidate (Item, Work, Evidence, Status, Receipt'Access);
            if Status.Kind /= Results.Success or else Receipt.Owner /= Owner
              or else Receipt.Generation /= Original_Fence or else not Pending.Keys.Contains (S (Pending.Primary))
            then raise Unavailable; end if;
            Pending.Keys.Delete (S (Pending.Primary));
         end;
      end if;
      if not Pending.Keys.Is_Empty then
         Portfolio_Leases (Item, Claim, Generation, Owner, Expires, Pending.Keys, Result);
         if Result.Kind /= Results.Success then return; end if;
         Claimed := True;
      end if;
      if Original_Fence > 0 then
         Pending.Keys.Insert (S (Pending.Primary), Original_Fence);
      end if;
      declare
         Extra : Contexts (1 .. Head.Nodes.Last_Index);
         Count : Natural := 0;
         Current : Schema.Work_Item;
      begin
         for Node of Head.Nodes loop
            if Node.Source.Context /= AQ.Production then
               Count := Count + 1;
               Extra (Count) := (Node.Project.Quality_Project_Id, Node.Source.Root, Node.Source.Context);
            end if;
         end loop;
         if Capture (Item, Generation, Database_Path, S (Head.Assessment), Extra (1 .. Count)) /= Head then
            raise Unavailable;
         end if;
         Decoding.Read_Work (Item, Work, Current, Status);
         if Status.Kind /= Results.Success or else not Schema."=" (Current, Job) then raise Unavailable; end if;
      end;
      Portfolio_Leases (Item, Verify, Generation, Owner, Expires, Pending.Keys, Result);
      if Result.Kind /= Results.Success then raise Unavailable; end if;
      Held := Pending;
   exception
      when others =>
         if Claimed then
            Release (Item, Pending, Status);
         end if;
         Result := Results.Make_Result (Results.Stale_Evidence, "portfolio inputs changed or unavailable");
   end Acquire;

   procedure Hold_Candidate
     (Item : in out Store; Generation : Positive; Database_Path, Work, Owner : String;
      Expires, Original_Fence : Interfaces.Unsigned_64;
      Held : out Reservation; Result : out Results.Operation_Result) is
   begin
      if Original_Fence = 0 then
         Held := (others => <>);
         Result := Results.Make_Result (Results.Invalid_Request, "missing original execution fence");
         return;
      end if;
      Acquire (Item, Generation, Database_Path, Work, Owner, Expires, False, Held, Result, Original_Fence);
   end Hold_Candidate;

   procedure Reserve
     (Item : in out Store; Generation : Positive; Database_Path, Work, Owner : String;
      Expires : Interfaces.Unsigned_64; Held : out Reservation; Result : out Results.Operation_Result) is
   begin
      Acquire (Item, Generation, Database_Path, Work, Owner, Expires, False, Held, Result);
   end Reserve;

   procedure Take_Next
     (Item : in out Store; Queue : in out Scheduler.Scheduler_Type; Generation : Positive;
      Database_Path, Owner : String; Expires : Interfaces.Unsigned_64;
      Kind : out Scheduler.Work_Resource; Held : out Reservation; Result : out Results.Operation_Result) is
      Skip : Scheduler.Work_Ids.Set;
      Id : Text;
      Found : Boolean;
   begin
      Held := (others => <>);
      Kind := Scheduler.Agent_Resource;
      Result := Results.Make_Result (Results.Not_Ready, "no available portfolio work");
      for Attempt in 1 .. Natural'Min (Scheduler.Pending_Count (Queue), 256) loop
         Scheduler.Take_Next (Queue, Id, Kind, Found, Skip);
         exit when not Found;
         Acquire (Item, Generation, Database_Path, S (Id), Owner, Expires, True, Held, Result);
         if Result.Kind = Results.Success then return; end if;
         Scheduler.Defer_Work (Queue, S (Id));
         exit when Result.Kind /= Results.Not_Ready;
         Skip.Insert (S (Id));
      end loop;
   end Take_Next;

   function Binding
     (Item : in out Store; Held : Reservation; Generation : Positive; Producer : Identities.Project_Key;
      Packet : Qualification.Request) return String is
      Status : Results.Operation_Result;
      Keys : Fences.Map := Held.Keys;
   begin
      if Held.Coordinator /= Identity (Item) or else Held.Generation /= Generation
        or else Held.Job /= Packet.Candidate.Work_Id or else Held.Primary /= Resource (Producer)
        or else Packet.Lease_Owner /= Held.Owner or else Packet.Lease_Resource /= Held.Primary
        or else Packet.Lease_Generation /= Fence (Held)
      then raise Unavailable; end if;
      Portfolio_Leases (Item, Verify, Generation, S (Held.Owner), Packet.Valid_Until, Keys, Status);
      if Status.Kind /= Results.Success then raise Unavailable; end if;
      return Fence_Binding (S (Held.Owner), Keys);
   end Binding;
end Quality_Manager.Storage.Portfolio.Scheduling;
