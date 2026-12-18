with Quality_Manager.Resources;

separate (Quality_Manager_Test_Suite)
procedure Test_Capacity_Leases (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package S renames Quality_Manager.Storage;
   package R renames Quality_Manager.Results;
   subtype Amount is Quality_Manager.Resources.Amount;
   Root : constant String := "/tmp/qm-test-capacity-leases";
   Path : constant String := Root & "/store.db";
   DB : S.Store;
   Status : R.Operation_Result;
   A : constant String (1 .. 64) := [others => 'a'];
   B : constant String (1 .. 64) := [others => 'b'];
   Owner : constant String (1 .. 64) := [others => 'c'];
   Request : S.Capacity_Request;
   Now : constant Amount := Amount (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
   Until_Time : constant Amount := Now + 300;
   Generation, Old : Amount := 0;
   Winner : String (1 .. 64);
   type Outcome is record
      Code : R.Result_Kind := R.Execution_Error;
      Fence : Amount := 0;
   end record;
   Left, Right : Outcome;

   procedure Act (Action : S.Capacity_Action; Job, Worker : String; Expires : Amount;
                  Fence : in out Amount; Expected : R.Result_Kind) is
   begin
      S.Capacity_Lease (DB, Action, Job, Worker, Expires, Fence, Status, Request);
      Assert (Status.Kind = Expected, S.Capacity_Action'Image (Action) & " " & R.Message (Status));
   end Act;
begin
   if Ada.Directories.Exists (Root) then Ada.Directories.Delete_Tree (Root); end if;
   Ada.Directories.Create_Directory (Root);
   S.Open (DB, Path, True, Status);
   Assert (Status.Kind = R.Success, "capacity store");
   Request.Root := To_Unbounded_String (Root);
   Request.Policy.Validated := True;
   Request.Policy.Resource_Sampling_Seconds := 300;
   Request.Scratch := (True, 1);
   Request.Observation :=
     (Version => 1, Root => Request.Root, Observed => Now, Memory => (True, 6_144 * 1_048_576),
      Disk => (True, 20_000 * 1_048_576), CPU_Percent => (True, 0), Processors => (True, 8), others => <>);
   Act (S.Reserve_Capacity, A, "", Until_Time, Generation, R.Invalid_Request);
   Act (S.Reserve_Capacity, A, Owner, Now, Generation, R.Stale_Evidence);
   Request.Observation.Version := 2;
   Act (S.Reserve_Capacity, A, Owner, Until_Time, Generation, R.Incompatible_Contract);
   Request.Observation.Version := 1;
   declare
      task type Client (First : Boolean);
      task body Client is
         Local : Outcome;
         Result : R.Operation_Result;
      begin
         S.Capacity_Lease (DB, S.Reserve_Capacity, (if First then A else B), Owner, Until_Time,
                           Local.Fence, Result, Request);
         Local.Code := Result.Kind;
         if First then Left := Local; else Right := Local; end if;
      end Client;
      One : Client (True);
      Two : Client (False);
   begin
      null;
   end;
   Assert ((Left.Code = R.Success and then Right.Code = R.Resource_Limit)
           or else (Right.Code = R.Success and then Left.Code = R.Resource_Limit), "exactly one worker fits");
   Winner := (if Left.Code = R.Success then A else B);
   Assert (Left.Fence + Right.Fence = 1, "failed claim leaked a generation");
   S.Close (DB, Status);
   Assert (Status.Kind = R.Success, "close");
   S.Open (DB, Path, True, Status);
   Assert (Status.Kind = R.Success, "reopen");
   Act (S.Reserve_Capacity, Winner, Owner, Until_Time, Generation, R.Success);
   Assert (Generation = 1, "restart replay");
   Request.Root := To_Unbounded_String (Root & "/different");
   Request.Observation.Root := Request.Root;
   Act (S.Reserve_Capacity, Winner, Owner, Until_Time, Old, R.Stale_Evidence);
   Request.Root := To_Unbounded_String (Root);
   Request.Observation.Root := Request.Root;
   Act (S.Check_Capacity, Winner, Owner, Until_Time, Generation, R.Success);
   Act (S.Release_Capacity, Winner, B, Until_Time, Generation, R.Stale_Evidence);
   Act (S.Release_Capacity, Winner, Owner, Until_Time + 1, Generation, R.Stale_Evidence);
   Act (S.Release_Capacity, Winner, Owner, Until_Time, Generation, R.Success);
   Act (S.Release_Capacity, Winner, Owner, Until_Time, Generation, R.Success);
   Act (S.Check_Capacity, Winner, Owner, Until_Time, Generation, R.Stale_Evidence);
   Old := Generation;
   Generation := 0;
   Act (S.Reserve_Capacity, Winner, Owner, Until_Time, Generation, R.Stale_Evidence);
   Act (S.Reserve_Capacity, Winner, Owner, Until_Time + 1, Generation, R.Success);
   Assert (Generation = 2, "fence not advanced");
   Act (S.Release_Capacity, Winner, Owner, Until_Time + 1, Old, R.Stale_Evidence);
   Act (S.Check_Capacity, Winner, Owner, Until_Time + 1, Generation, R.Success);
   Act (S.Release_Capacity, Winner, Owner, Until_Time + 1, Generation, R.Success);
   S.Close (DB, Status);
   Assert (Status.Kind = R.Success, "close final lease store");
end Test_Capacity_Leases;
