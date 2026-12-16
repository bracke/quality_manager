separate (Quality_Manager_Test_Suite)
procedure Test_Inventory_Atomicity (Item : in out Fixture) is
   pragma Unreferenced (Item);
   Path : constant String := "/tmp/qm-phase12-b05-inventory-atomicity.db";
   Store : aliased Quality_Manager.Storage.Store;
   Queue : aliased Quality_Manager.Scheduler.Scheduler_Type;
   Quality : Quality_Manager.Integrations.Quality.Adapter;
   Planner : Quality_Manager.Integrations.Improve.Adapter;
   Runner : Quality_Manager.Integrations.Runner.Adapter;
   Context : Quality_Manager.Maintenance.Context;
   Result, Closed : Quality_Manager.Results.Operation_Result;
   Records : Quality_Manager.Storage.Entity_Vectors.Vector;
   Before : Unbounded_String;
   function Snapshot return String is
      Binding : Unbounded_String;
   begin
      for Kind in Quality_Manager.Storage.Record_Kind loop
         Quality_Manager.Storage.List (Store, Kind, Records, 100_000, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "inventory state remains readable");
         for Value of Records loop
            Append (Binding, Quality_Manager.Storage.Record_Kind'Image (Value.Kind));
            Append (Binding, To_String (Value.Entity_Key));
            Append (Binding, To_String (Value.State));
            Append (Binding, To_String (Value.Payload));
            Append (Binding, Interfaces.Unsigned_64'Image (Value.Generation));
         end loop;
      end loop;
      return Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Binding))]);
   end Snapshot;
begin
   if Ada.Directories.Exists (Path) then Ada.Directories.Delete_File (Path); end if;
   Quality_Manager.Storage.Open (Store, Path, True, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "isolated inventory store opens");
   Quality_Manager.Scheduler.Initialize (Queue);
   Quality_Manager.Scheduler.Configure (Queue, Store'Unchecked_Access, 1, 1);
   Quality_Manager.Integrations.Quality.Initialize
     (Quality, "./bin/qm_adapter_fixture", "quality.db-inventory-late-invalid");
   Quality_Manager.Integrations.Improve.Initialize
     (Planner, "./bin/qm_adapter_fixture", "improve.toml", "quality.db", "improve.db");
   Quality_Manager.Integrations.Runner.Initialize (Runner, "./bin/qm_adapter_fixture");
   Quality_Manager.Maintenance.Initialize
     (Context, Store'Unchecked_Access, Queue'Unchecked_Access, Quality, Planner, Runner, 60);
   Before := To_Unbounded_String (Snapshot);
   Quality_Manager.Maintenance.Run_Cycle (Context, "", False, Result);
   Assert (Result.Kind = Quality_Manager.Results.Incompatible_Contract,
           "a malformed later authoritative inventory item refuses the whole inventory");
   Assert (Ada.Strings.Fixed.Index (Quality_Manager.Results.Message (Result), "invalid project inventory item") > 0,
           "regression must reach inventory validation after a valid owner UUID");
   Assert (Snapshot = To_String (Before),
           "invalid later inventory row must not persist earlier projects or cycles");
   Quality_Manager.Scheduler.Shutdown (Queue);
   Quality_Manager.Storage.Close (Store, Closed);
   Assert (Closed.Kind = Quality_Manager.Results.Success, "refused inventory store closes");
end Test_Inventory_Atomicity;
