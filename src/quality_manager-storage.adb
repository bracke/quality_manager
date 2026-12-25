with Quality_Manager.Frames;
with GNAT.SHA256;
with Ada.Directories;
with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Exceptions;
with Ada.IO_Exceptions;
with Ada.Strings.Fixed;
with Quality_Manager.Source_Bindings;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Strings.Wide_Wide_Unbounded;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

with Database.Catalog;
with Database.Predicates;
with Database.Rows;
with Database.Sessions;
with Database.Status;
with Database.Tables;
with Database.Transactions;
with Database.Types;
with Database.UUIDs;
with Database.Values;

with Quality_Manager.Transitions;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;

package body Quality_Manager.Storage is
   use type Database.Status_Code;
   use type Interfaces.Unsigned_64;
   use type Quality_Manager.Results.Result_Kind;
   use type Quality_Manager.Model.Work_State;
   use Ada.Strings.Wide_Wide_Unbounded;

   type Serialization (Gate : not null access GNAT.Semaphores.Binary_Semaphore) is
     new Ada.Finalization.Limited_Controlled with null record;
   overriding procedure Initialize (Item : in out Serialization);
   overriding procedure Finalize (Item : in out Serialization);

   overriding procedure Initialize (Item : in out Serialization) is
   begin
      Item.Gate.Seize;
   end Initialize;

   overriding procedure Finalize (Item : in out Serialization) is
   begin
      Item.Gate.Release;
   end Finalize;
   use Quality_Manager.Results;

   Table_Name : constant Wide_Wide_String := "quality_manager_records";

   function Encode (Text : String) return Wide_Wide_String is
     (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Text));

   function Decode (Text : Wide_Wide_String) return String is
     (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Text));

   function Image (Kind : Record_Kind) return String is
     (Ada.Strings.Fixed.Trim (Record_Kind'Image (Kind), Ada.Strings.Both));

   function Number_Image (Value : Positive) return String is
     (Ada.Strings.Fixed.Trim (Positive'Image (Value), Ada.Strings.Both));

   function To_Row (Item : Stored_Entity) return Database.Rows.Row is separate;

   function From_Row (Row : Database.Rows.Row) return Stored_Entity is
   begin
      if Database.Rows.Column_Count (Row) /= 7 then
         raise Ada.IO_Exceptions.Data_Error with "coordinator record has the wrong column count";
      end if;
      return
        (Internal_Id => Positive (Database.Rows.Get (Row, 0).Int),
         Kind        => Record_Kind'Value (Decode (To_Wide_Wide_String (Database.Rows.Get (Row, 1).Text))),
         Entity_Key  => To_Unbounded_String
           (Decode (To_Wide_Wide_String (Database.Rows.Get (Row, 2).Text))),
         State       => To_Unbounded_String
           (Decode (To_Wide_Wide_String (Database.Rows.Get (Row, 3).Text))),
         Payload     => To_Unbounded_String
           (Decode (To_Wide_Wide_String (Database.Rows.Get (Row, 4).Text))),
         Terminal    => Database.Rows.Get (Row, 5).Bool,
         Generation  => Interfaces.Unsigned_64 (Database.Rows.Get (Row, 6).Long_Int));
   exception
      when Constraint_Error =>
         raise Ada.IO_Exceptions.Data_Error with "coordinator record is malformed";
   end From_Row;

   function Key_Of (Item : Stored_Entity) return Positive is (Item.Internal_Id);
   function Key_Value (Key : Positive) return Database.Values.Value is
     (Database.Values.From_Integer (Key));

   package Entity_Tables is new Database.Tables.Typed
     (Stored_Entity, Positive, To_Row, From_Row, Key_Of, Key_Value);

   function New_Schema return Database.Schema.Table_Schema is
      Result : Database.Schema.Table_Schema;
   begin
      Result.Name := To_Unbounded_Wide_Wide_String (Table_Name);
      Database.Schema.Add_Column (Result, "internal_id", Database.Types.Integer_Value, False, True);
      Database.Schema.Add_Column (Result, "record_kind", Database.Types.Text_Value, False);
      Database.Schema.Add_Column (Result, "entity_key", Database.Types.Text_Value, False);
      Database.Schema.Add_Column (Result, "state", Database.Types.Text_Value, False);
      Database.Schema.Add_Column (Result, "payload", Database.Types.Text_Value, False);
      Database.Schema.Add_Column (Result, "terminal", Database.Types.Boolean_Value, False);
      Database.Schema.Add_Column (Result, "generation", Database.Types.Long_Integer_Value, False);
      return Result;
   end New_Schema;

   function Database_Failure
     (Status  : Database.Status.Result;
      Context : String) return Operation_Result is
      Kind : constant Result_Kind :=
        (case Status.Code is
            when Database.Status.Not_Found => Not_Found,
            when Database.Status.Duplicate_Key | Database.Status.Already_Exists => Integrity_Error,
            when Database.Status.Transaction_Conflict | Database.Status.Lock_Error => Temporarily_Unavailable,
            when Database.Status.Invalid_File | Database.Status.Corrupt_File | Database.Status.Corruption_Detected
               | Database.Status.WAL_Corruption | Database.Status.Corrupt_Index => Integrity_Error,
            when others => Execution_Error);
   begin
      return Make_Result
        (Kind,
         Context & ": " & Decode (To_Wide_Wide_String (Status.Message)),
         "qm.storage.database." & Ada.Strings.Fixed.Trim (Database.Status_Code'Image (Status.Code), Ada.Strings.Both));
   end Database_Failure;

   procedure Begin_Read
     (Item   : in out Store;
      Tx     : out Database.Transactions.Transaction;
      Result : out Operation_Result) is
   begin
      Database.Transactions.Begin_Read (Item.DB, Tx);
      if Database.Status.Is_Ok (Database.Transactions.Result (Tx)) then
         Result := Make_Result (Success);
      else
         Result := Database_Failure (Database.Transactions.Result (Tx), "begin read transaction");
      end if;
   end Begin_Read;

   procedure Begin_Write
     (Item   : in out Store;
      Tx     : out Database.Transactions.Transaction;
      Result : out Operation_Result) is
   begin
      if not Item.Writable then
         Result := Make_Result (Authorization_Required, "store is read-only", "qm.storage.read-only");
         return;
      end if;
      Database.Transactions.Begin_Write (Item.DB, Tx);
      if Database.Status.Is_Ok (Database.Transactions.Result (Tx)) then
         Result := Make_Result (Success);
      else
         Result := Database_Failure (Database.Transactions.Result (Tx), "begin write transaction");
      end if;
   end Begin_Write;

   function Same (Left, Right : Stored_Entity) return Boolean is
     (Left.Kind = Right.Kind
      and then Left.Entity_Key = Right.Entity_Key
      and then Left.State = Right.State
      and then Left.Payload = Right.Payload
      and then Left.Terminal = Right.Terminal
      and then Left.Generation = Right.Generation);

   function Same_Current_Content (Left, Right : Stored_Entity) return Boolean is
     (Left.Kind = Right.Kind
      and then Left.Entity_Key = Right.Entity_Key
      and then Left.State = Right.State
      and then Left.Payload = Right.Payload
      and then Left.Terminal = Right.Terminal);

   function Validate_Entity (Value : Stored_Entity) return Operation_Result is
   begin
      if Length (Value.Entity_Key) = 0 then
         return Make_Result (Invalid_Request, "entity key must not be empty", "qm.storage.empty-key");
      elsif Value.Generation = 0 then
         return Make_Result (Invalid_Request, "entity generation must be positive", "qm.storage.generation");
      elsif Value.Kind = Metadata_Record then
         return Make_Result
           (Authorization_Required, "schema metadata is managed internally", "qm.storage.metadata-write");
      elsif Value.Kind = Event_Record and then not Value.Terminal then
         return Make_Result (Invalid_Request, "events are append-only terminal records", "qm.event.terminal");
      elsif Value.Kind = Work_Item_Record then
         declare
            State : Quality_Manager.Model.Work_State;
         begin
            begin
               State := Quality_Manager.Model.Work_State'Value (To_String (Value.State));
            exception
               when Constraint_Error =>
                  return Make_Result
                    (Incompatible_Contract, "unknown work state", "qm.transition.unknown-state");
            end;
            if Value.Terminal /= Quality_Manager.Transitions.Is_Terminal (State) then
               return Make_Result
                 (Invalid_Request, "work terminal marker disagrees with state", "qm.transition.terminal-marker");
            end if;
         end;
      elsif Value.Kind = Journal_Record then
         declare
            State : Quality_Manager.Journal.Journal_State;
         begin
            begin
               State := Quality_Manager.Journal.Journal_State'Value (To_String (Value.State));
            exception
               when Constraint_Error =>
                  return Make_Result
                    (Incompatible_Contract, "unknown journal state", "qm.journal.unknown-state");
            end;
            if Value.Terminal /= Quality_Manager.Journal.Is_Terminal (State) then
               return Make_Result
                 (Invalid_Request, "journal terminal marker disagrees with state", "qm.journal.terminal-marker");
            end if;
         end;
      end if;
      return Make_Result (Success);
   end Validate_Entity;

   procedure Find_In_Transaction
     (Item       : in out Store;
      Tx         : in out Database.Transactions.Transaction;
      Entity_Key : String;
      Value      : out Stored_Entity;
      Status     : out Database.Status.Result) is
      Cursor : Entity_Tables.Cursor;
   begin
      Status := Entity_Tables.Scan
        (Tx, Item.DB, Item.Table,
         Database.Predicates.Column_Equals (2, Database.Values.From_Text (Encode (Entity_Key))),
         Cursor);
      if Database.Status.Is_Ok (Status) then
         if Entity_Tables.Has_Element (Cursor) then
            Value := Entity_Tables.Element (Cursor);
         else
            Status := Database.Status.Failure (Database.Status.Not_Found, "entity key not found");
         end if;
      end if;
   end Find_In_Transaction;

   --  Caller holds Gate; Open uses this helper to reopen without recursively seizing the semaphore.
   procedure Close_Store (Item : in out Store; Result : out Operation_Result) is
   begin
      if Database.Is_Open (Item.DB) then
         Database.Close (Item.DB);
         if Database.Is_Open (Item.DB) then
            Result := Database_Failure (Database.Last_Result (Item.DB), "close coordinator database");
            return;
         end if;
      end if;
      Item.Opened := False;
      Item.Writable := False;
      Item.Store_Id := Null_Unbounded_String;
      Item.Next_Id := 1;
      Result := Make_Result (Success);
   end Close_Store;

   procedure Open_Store
     (Item : in out Store; Path : String; Writable : Boolean;
      Result : out Operation_Result; Upgrade_Schema : Boolean := False;
      Require_Existing : Boolean := False; Lock_Wait : Database.Sessions.Wait_Time := 0.0) is separate;

   procedure Open
     (Item     : in out Store;
      Path     : String;
      Writable : Boolean;
      Result   : out Operation_Result;
      Upgrade_Schema : Boolean := False; Require_Existing : Boolean := False;
      Wait_For_Reader : Boolean := False) is separate;

   procedure With_Independent_Writer
     (Item : in out Store; Work : not null access procedure; Result : out Operation_Result) is separate;

   procedure Close (Item : in out Store; Result : out Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
   begin
      Close_Store (Item, Result);
   end Close;

   function Is_Open (Item : Store) return Boolean is (Item.Opened and then Database.Is_Open (Item.DB));
   function Identity (Item : Store) return String is (To_String (Item.Store_Id));
   function Location (Item : Store) return String is (if Is_Open (Item) then To_String (Item.Store_Path) else "");

   function Qualification_Key (Key : String) return Boolean is
     (Ada.Strings.Fixed.Index (Key, "capacity:") = Key'First
      or else Ada.Strings.Fixed.Index (Key, "production-stage:") = Key'First
      or else Ada.Strings.Fixed.Index (Key, "inbox:") = Key'First
      or else Ada.Strings.Fixed.Index (Key, "portfolio-impact:") = 1
      or else Ada.Strings.Fixed.Index (Key, "portfolio-graph:") = 1
      or else Ada.Strings.Fixed.Index (Key, "candidate-qualification:") = 1
      or else Ada.Strings.Fixed.Index (Key, "qualification-evidence:") = 1
      or else Ada.Strings.Fixed.Index (Key, "integration-context:") = 1
      or else Ada.Strings.Fixed.Index (Key, "integration-authorization:") = 1
      or else Ada.Strings.Fixed.Index (Key, "integration-outcome:") = 1
      or else Ada.Strings.Fixed.Index (Key, "integration-work:") = 1
      or else Ada.Strings.Fixed.Index (Key, "integration-fence:") = 1
      or else Ada.Strings.Fixed.Index (Key, "recovery-context:") = 1
      or else Ada.Strings.Fixed.Index (Key, "recovery-authorization:") = 1
      or else Ada.Strings.Fixed.Index (Key, "recovery-outcome:") = 1
      or else Ada.Strings.Fixed.Index (Key, "recovery-work:") = 1
      or else Ada.Strings.Fixed.Index (Key, "recovery-fence:") = 1);

   function Project_Record_Key (Project : Quality_Manager.Identities.Project_Key) return String is
     ("project:" & Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (To_String (Project.Quality_Database_Id)),
          Quality_Manager.Identities.Number_Value (Interfaces.Unsigned_64 (Project.Quality_Project_Id)),
          Quality_Manager.Identities.Text_Value (To_String (Project.Canonical_Path))]));

   procedure Merge_Project_Observation
     (Existing : Stored_Entity; Updated : in out Stored_Entity; Result : out Operation_Result) is separate;

   procedure Put_Current_Record
     (Item : in out Store; Value : Stored_Entity; Result : out Operation_Result;
      Preserve_Metadata : Boolean) is separate;

   procedure Put_Current
     (Item : in out Store; Value : Stored_Entity; Result : out Operation_Result) is
   begin
      Put_Current_Record (Item, Value, Result, Preserve_Metadata => False);
   end Put_Current;

   procedure Put_Project_Observation
     (Item : in out Store; Value : Stored_Entity; Result : out Operation_Result) is
   begin
      Put_Current_Record (Item, Value, Result, Preserve_Metadata => True);
   end Put_Project_Observation;

   procedure Read
     (Item       : in out Store;
      Entity_Key : String;
      Value      : out Stored_Entity;
      Result     : out Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx     : Database.Transactions.Transaction;
      Status : Database.Status.Result;
   begin
      Begin_Read (Item, Tx, Result);
      if Result.Kind /= Success then
         return;
      end if;
      Find_In_Transaction (Item, Tx, Entity_Key, Value, Status);
      Database.Transactions.Rollback (Tx);
      Result :=
        (if Database.Status.Is_Ok (Status)
         then Make_Result (Success)
         else Database_Failure (Status, "read coordinator entity"));
   end Read;

   procedure List
     (Item    : in out Store;
      Kind    : Record_Kind;
      Values  : out Entity_Vectors.Vector;
      Maximum : Positive;
      Result  : out Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx     : Database.Transactions.Transaction;
      Cursor : Entity_Tables.Cursor;
      Status : Database.Status.Result;
      Filter : constant Database.Predicates.Predicate :=
        Database.Predicates.Column_Equals
          (1, Database.Values.From_Text (Encode (Image (Kind))));
   begin
      Values.Clear;
      Begin_Read (Item, Tx, Result);
      if Result.Kind /= Success then
         return;
      end if;
      Status := Entity_Tables.Scan (Tx, Item.DB, Item.Table, Filter, Cursor);
      while Database.Status.Is_Ok (Status) and then Entity_Tables.Has_Element (Cursor) loop
         if Natural (Values.Length) = Maximum then
            Database.Transactions.Rollback (Tx);
            Result := Make_Result
              (Integrity_Error, "coordinator record scan limit exceeded", "qm.storage.scan-limit");
            return;
         end if;
         Values.Append (Entity_Tables.Element (Cursor));
         Status := Entity_Tables.Next (Tx, Item.DB, Item.Table, Filter, Cursor);
      end loop;
      Database.Transactions.Rollback (Tx);
      Result :=
        (if Database.Status.Is_Ok (Status)
         then Make_Result (Success)
         else Database_Failure (Status, "scan coordinator records"));
   end List;

   procedure Transition_Work
     (Item           : in out Store;
      Work_Key       : String;
      Expected_State : Quality_Manager.Model.Work_State;
      New_State      : Quality_Manager.Model.Work_State;
      Event_Key      : String;
      Cause          : String;
      Evidence       : String;
      Result         : out Operation_Result) is separate;

   function Blob_Reference (Value, Domain : String) return String;
   procedure Store_Blob
     (Item : in out Store; Tx : in out Database.Transactions.Transaction;
      Prefix, Value : String; Next_Id : in out Positive; Status : in out Database.Status.Result);
   procedure Read_Blob
     (Item : in out Store; Tx : in out Database.Transactions.Transaction;
      Prefix, Reference, Domain : String; Value : out Unbounded_String; Result : out Operation_Result;
      Maximum : Positive := 16_384);

   function Lease_Time return Interfaces.Unsigned_64 is
     (Interfaces.Unsigned_64 (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));

   function Fence_Binding (Owner : String; Keys : Fences.Map) return String is
      Data : Unbounded_String;
   begin
      Frames.Put (Data, "portfolio-fences-v1");
      Frames.Put (Data, Owner);
      Frames.Put (Data, Keys.Length'Image);
      for Cursor in Keys.Iterate loop
         Frames.Put (Data, Fences.Key (Cursor));
         Frames.Put (Data, Fences.Element (Cursor)'Image);
      end loop;
      return To_String (Data);
   end Fence_Binding;

   function Capacity_Seal (Item : Store; Row : Stored_Entity) return String is
      Data : Unbounded_String;
   begin
      Frames.Put (Data, "capacity-v1");
      Frames.Put (Data, Identity (Item));
      Frames.Put (Data, To_String (Row.Entity_Key));
      Frames.Put (Data, Row.Generation'Image);
      Frames.Put (Data, Row.Terminal'Image);
      Frames.Put (Data, To_String (Row.Payload));
      return "CAP1:" & GNAT.SHA256.Digest (To_String (Data));
   end Capacity_Seal;

   procedure Explain_Capacity
     (Item : in out Store; Job : String; Reply : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Results.Operation_Result) is separate;

   procedure Capacity_Lease
     (Item : in out Store; Action : Capacity_Action; Job, Owner : String;
      Expires : Resources.Amount; Fence : in out Resources.Amount;
      Result : out Results.Operation_Result; Request : Capacity_Request := (others => <>);
      Fresh_Only : Boolean := False) is separate;

   procedure Portfolio_Leases
     (Item : in out Store; Action : Lease_Action; Graph : Positive; Owner : String;
      Expires : Interfaces.Unsigned_64; Keys : in out Fences.Map; Result : out Results.Operation_Result) is separate;

   procedure Check_Reservation
     (Item : in out Store; Held : Portfolio_Reservation; Work, Resource, Owner : String;
      Generation, Expires : Interfaces.Unsigned_64; Result : out Results.Operation_Result) is
      Keys : Fences.Map := Held.Keys;
   begin
      if not Held.Dispatchable or else Held.Coordinator /= Identity (Item) or else Held.Job /= Work
        or else Held.Primary /= Resource or else Held.Owner /= Owner or else not Keys.Contains (Resource)
        or else Keys.Element (Resource) /= Generation
      then
         Result := Make_Result (Authorization_Required, "portfolio reservation mismatch");
         return;
      end if;
      Portfolio_Leases (Item, Verify, Held.Generation, Owner, Expires, Keys, Result);
   end Check_Reservation;

   function Impact_Key (Project : Identities.Project_Key; Evidence : Qualification.Witness) return String is
     ("portfolio-impact:" & Identities.Canonical_Digest
        ([Identities.Text_Value (Project_Record_Key (Project)),
          Identities.Text_Value (Qualification.Witness_Digest (Qualification.Impact, Evidence))]));

   procedure Check_Impact
     (Item : in out Store; Tx : in out Database.Transactions.Transaction;
      Project : Identities.Project_Key; Evidence : Qualification.Witness; Result : out Operation_Result;
      Document : access Unbounded_String := null) is separate;

   procedure Save_Impact
     (Item : in out Store; Project : Identities.Project_Key; Evidence : Qualification.Witness;
      Generation : Positive; Document : String; Result : out Results.Operation_Result) is separate;

   procedure Read_Impact
     (Item : in out Store; Project : Identities.Project_Key; Evidence : Qualification.Witness;
      Document : out Ada.Strings.Unbounded.Unbounded_String; Result : out Results.Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx : Database.Transactions.Transaction;
      Data : aliased Unbounded_String;
   begin
      Document := Null_Unbounded_String;
      Begin_Read (Item, Tx, Result);
      if Result.Kind /= Success then return; end if;
      Check_Impact (Item, Tx, Project, Evidence, Result, Data'Access);
      Database.Transactions.Rollback (Tx);
      if Result.Kind = Success then Document := Data; end if;
   end Read_Impact;

   procedure Read_Qualification_In_Transaction
     (Item : in out Store; Tx : in out Database.Transactions.Transaction;
      Digest, Expected_Binding : String; Payload : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Record_Qualification
     (Item : in out Store; Payload : String; Now : Interfaces.Unsigned_64;
      Digest : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Read_Qualification
     (Item : in out Store; Digest : String; Payload : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Process_Qualified_Integration
     (Item : in out Store; Context : String; Now : Interfaces.Unsigned_64; Authorize : Boolean;
      Reply : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Process_Qualified_Recovery
     (Item : in out Store; Context : String; Now : Interfaces.Unsigned_64; Authorize : Boolean;
      Reply : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Prepare_Qualified_Recovery
     (Item : in out Store; Context : String; Now : Interfaces.Unsigned_64; Result : out Operation_Result) is
      Unused : Unbounded_String;
   begin
      Process_Qualified_Recovery (Item, Context, Now, False, Unused, Result);
   end Prepare_Qualified_Recovery;

   procedure Authorize_Qualified_Recovery
     (Item : in out Store; Request : String; Now : Interfaces.Unsigned_64;
      Reply : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Read_Recovery_Context
     (Item : in out Store; Operation : String; Context : out Unbounded_String;
      Result : out Operation_Result) is separate;

   procedure Read_Work_Recovery_Context
     (Item : in out Store; Work_Id : String; Context : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Read_Recovery_Authorization
     (Item : in out Store; Operation : String; Reply, Authorization_Id : out Unbounded_String;
      Result : out Operation_Result) is separate;

   function Operation_Key (Operation : Quality_Manager.Identities.Operation_Id) return String;

   procedure Recovery_Outcome
     (Item : in out Store; Operation : String; Payload : in out Unbounded_String; Exit_Status : in out Integer;
      Writing : Boolean; Result : out Operation_Result) is separate;

   procedure Record_Recovery_Outcome
     (Item : in out Store; Operation, Payload : String; Exit_Status : Integer; Result : out Operation_Result) is
      Document : Unbounded_String := To_Unbounded_String (Payload);
      Code : Integer := Exit_Status;
   begin
      Recovery_Outcome (Item, Operation, Document, Code, True, Result);
   end Record_Recovery_Outcome;

   procedure Read_Recovery_Outcome
     (Item : in out Store; Operation : String; Payload : out Unbounded_String; Exit_Status : out Integer;
      Result : out Operation_Result) is
   begin
      Payload := Null_Unbounded_String;
      Exit_Status := -1;
      Recovery_Outcome (Item, Operation, Payload, Exit_Status, False, Result);
   end Read_Recovery_Outcome;

   procedure Prepare_Qualified_Integration
     (Item : in out Store; Context : String; Now : Interfaces.Unsigned_64; Result : out Operation_Result) is
      Unused : Unbounded_String;
   begin
      Process_Qualified_Integration (Item, Context, Now, False, Unused, Result);
   end Prepare_Qualified_Integration;

   procedure Authorize_Qualified_Integration
     (Item : in out Store; Request : String; Now : Interfaces.Unsigned_64;
      Reply : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Read_Integration_Context
     (Item : in out Store; Operation : String; Context : out Unbounded_String;
      Result : out Operation_Result) is separate;

   procedure Read_Work_Integration_Context
     (Item : in out Store; Work_Id : String; Context : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Integration_Outcome
     (Item : in out Store; Operation : String; Payload : in out Unbounded_String;
      Writing : Boolean; Result : out Operation_Result) is separate;

   procedure Record_Integration_Outcome
     (Item : in out Store; Operation, Payload : String; Result : out Operation_Result) is
      Value : Unbounded_String := To_Unbounded_String (Payload);
   begin
      Integration_Outcome (Item, Operation, Value, True, Result);
   end Record_Integration_Outcome;

   procedure Read_Integration_Outcome
     (Item : in out Store; Operation : String; Payload : out Unbounded_String; Result : out Operation_Result) is
   begin
      Payload := Null_Unbounded_String;
      Integration_Outcome (Item, Operation, Payload, False, Result);
   end Read_Integration_Outcome;

   procedure Advance_Candidate
     (Item : in out Store;
      Value : Quality_Manager.Candidates.Evidence;
      Expected_State, New_State : Quality_Manager.Model.Work_State;
      Expected_Generation : Interfaces.Unsigned_64;
      Lease_Owner : String;
      Lease_Generation, Now : Interfaces.Unsigned_64;
      Cause : String;
      Result : out Operation_Result;
      Permit : access constant Correction_Permit := null;
      Restart_Verification : Boolean := False;
      New_Measurement : Boolean := False) is separate;

   procedure Read_Candidate
     (Item : in out Store;
      Work_Key : String;
      Value : out Quality_Manager.Candidates.Evidence;
      Result : out Operation_Result;
      Fence : access Candidate_Fence := null) is separate;

   procedure Read_Retired_Candidate
     (Item : in out Store; Work_Key, Subject : String;
      Value : out Quality_Manager.Candidates.Evidence;
      Result : out Operation_Result) is separate;

   procedure Complete_Cycle
     (Item           : in out Store;
      Cycle_Key      : String;
      Expected_State : Quality_Manager.Model.Work_State;
      Event_Key      : String;
      Cause          : String;
      Evidence       : String;
      Result         : out Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx       : Database.Transactions.Transaction;
      Cycle    : Stored_Entity;
      Existing : Stored_Entity;
      Event    : Stored_Entity;
      Status   : Database.Status.Result;
      Expected : constant String := Quality_Manager.Model.Work_State'Image (Expected_State);
      Completed : constant String := Quality_Manager.Model.Work_State'Image
        (Quality_Manager.Model.Verified);
   begin
      Begin_Write (Item, Tx, Result);
      if Result.Kind /= Success then
         return;
      end if;
      Find_In_Transaction (Item, Tx, Cycle_Key, Cycle, Status);
      if not Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "load cycle for completion");
         return;
      elsif Cycle.Kind /= Cycle_Record or else To_String (Cycle.State) /= Expected
        or else Cycle.Terminal
      then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result
           (Invalid_Request, "cycle state precondition failed", "qm.cycle.stale");
         return;
      end if;
      Find_In_Transaction (Item, Tx, Event_Key, Existing, Status);
      if Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Integrity_Error, "event identity already exists", "qm.event.duplicate");
         return;
      elsif Status.Code /= Database.Status.Not_Found then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "check cycle event identity");
         return;
      end if;

      Cycle.State := To_Unbounded_String (Completed);
      Cycle.Terminal := True;
      Cycle.Generation := Cycle.Generation + 1;
      Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Cycle);
      Event :=
        (Internal_Id => Item.Next_Id,
         Kind => Event_Record,
         Entity_Key => To_Unbounded_String (Event_Key),
         State => To_Unbounded_String (Expected & "->" & Completed),
         Payload => To_Unbounded_String ("cause=" & Cause & ASCII.LF & "evidence=" & Evidence),
         Terminal => True,
         Generation => 1);
      if Database.Status.Is_Ok (Status) then
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Event);
      end if;
      if Database.Status.Is_Ok (Status) then
         Status := Database.Transactions.Commit (Tx);
      else
         Database.Transactions.Rollback (Tx);
      end if;
      if Database.Status.Is_Ok (Status) then
         Item.Next_Id := Item.Next_Id + 1;
         Result := Make_Result (Success);
      else
         Result := Database_Failure (Status, "commit cycle completion and event");
      end if;
   exception
      when Constraint_Error =>
         Result := Make_Result (Integrity_Error, "cycle generation exhausted", "qm.cycle.generation");
   end Complete_Cycle;

   procedure Acquire_Lease
     (Item                : in out Store;
      Resource_Key        : String;
      Owner               : String;
      Expected_Generation : Interfaces.Unsigned_64;
      New_Generation      : Interfaces.Unsigned_64;
      Expires_At          : Interfaces.Unsigned_64;
      Result              : out Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx       : Database.Transactions.Transaction;
      Lease    : Stored_Entity;
      Status   : Database.Status.Result;
      New_Row  : Boolean := False;
      Key      : constant String := "lease:" & Resource_Key;
   begin
      if New_Generation <= Expected_Generation then
         Result := Make_Result (Invalid_Request, "lease generation must increase", "qm.lease.generation");
         return;
      end if;
      Begin_Write (Item, Tx, Result);
      if Result.Kind /= Success then
         return;
      end if;
      Find_In_Transaction (Item, Tx, Key, Lease, Status);
      if Status.Code = Database.Status.Not_Found then
         if Expected_Generation /= 0 then
            Database.Transactions.Rollback (Tx);
            Result := Make_Result (Invalid_Request, "lease generation precondition failed", "qm.lease.stale");
            return;
         end if;
         Lease :=
           (Internal_Id => Item.Next_Id,
            Kind => Lease_Record,
            Entity_Key => To_Unbounded_String (Key),
            State => To_Unbounded_String (Owner),
            Payload => To_Unbounded_String (Interfaces.Unsigned_64'Image (Expires_At)),
            Terminal => False,
            Generation => New_Generation);
         New_Row := True;
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Lease);
      elsif not Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read lease");
         return;
      elsif Lease.Kind /= Lease_Record or else Lease.Generation /= Expected_Generation then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Invalid_Request, "lease generation precondition failed", "qm.lease.stale");
         return;
      else
         Lease.State := To_Unbounded_String (Owner);
         Lease.Payload := To_Unbounded_String (Interfaces.Unsigned_64'Image (Expires_At));
         Lease.Generation := New_Generation;
         Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Lease);
      end if;
      if Database.Status.Is_Ok (Status) then
         Status := Database.Transactions.Commit (Tx);
      else
         Database.Transactions.Rollback (Tx);
      end if;
      if Database.Status.Is_Ok (Status) then
         if New_Row then
            Item.Next_Id := Item.Next_Id + 1;
         end if;
         Result := Make_Result (Success);
      else
         Result := Database_Failure (Status, "commit lease");
      end if;
   end Acquire_Lease;

   procedure With_Assessment_Reservation
     (Item : in out Store; Project : Quality_Manager.Identities.Project_Key;
      Work_Id : String; Operation : Quality_Manager.Identities.Operation_Id;
      Lease : in out Assessment_Lease; Work : not null access procedure;
      Result : out Operation_Result) is separate;

   procedure Acquire_Exclusive_Lease
     (Item         : in out Store;
      Resource_Key : String;
      Owner        : String;
      Now          : Interfaces.Unsigned_64;
      Expires_At   : Interfaces.Unsigned_64;
      Generation   : in out Interfaces.Unsigned_64;
      Result       : out Operation_Result) is separate;

   procedure Renew_Exclusive_Lease
     (Item : in out Store; Resource_Key, Owner : String;
      Generation, Now, Expires_At : Interfaces.Unsigned_64;
      Result : out Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx : Database.Transactions.Transaction;
      Lease : Stored_Entity;
      Status : Database.Status.Result;
      Checked_Now : Interfaces.Unsigned_64;
   begin
      if Resource_Key = "" or else Owner = "" or else Generation = 0 or else Expires_At <= Now then
         Result := Make_Result (Invalid_Request, "invalid lease renewal", "qm.lease.renewal");
         return;
      end if;
      Begin_Write (Item, Tx, Result);
      if Result.Kind /= Success then return; end if;
      Checked_Now := Interfaces.Unsigned_64'Max
        (Now, Interfaces.Unsigned_64 (Long_Long_Integer'Max
          (0, Long_Long_Integer (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)))));
      Find_In_Transaction (Item, Tx, "lease:" & Resource_Key, Lease, Status);
      if not Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read lease for renewal");
         return;
      end if;
      if Lease.Kind /= Lease_Record or else To_String (Lease.State) /= Owner
        or else Lease.Generation /= Generation
        or else Interfaces.Unsigned_64'Value (To_String (Lease.Payload)) <= Checked_Now
        or else Expires_At <= Checked_Now
      then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Authorization_Required, "coordinator lease ownership was lost", "qm.lease.lost");
         return;
      end if;
      Lease.Payload := To_Unbounded_String (Interfaces.Unsigned_64'Image (Expires_At));
      Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Lease);
      if Database.Status.Is_Ok (Status) then
         Status := Database.Transactions.Commit (Tx);
      else
         Database.Transactions.Rollback (Tx);
      end if;
      Result := (if Database.Status.Is_Ok (Status) then Make_Result (Success)
                 else Database_Failure (Status, "renew exclusive lease"));
   exception
      when Constraint_Error =>
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Integrity_Error, "lease expiration is malformed", "qm.lease.payload");
   end Renew_Exclusive_Lease;

   procedure Release_Lease
     (Item         : in out Store;
      Resource_Key : String;
      Owner        : String;
      Generation   : Interfaces.Unsigned_64;
      Result       : out Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx     : Database.Transactions.Transaction;
      Lease  : Stored_Entity;
      Status : Database.Status.Result;
      Key    : constant String := "lease:" & Resource_Key;
   begin
      Begin_Write (Item, Tx, Result);
      if Result.Kind /= Success then
         return;
      end if;
      Find_In_Transaction (Item, Tx, Key, Lease, Status);
      if Status.Code = Database.Status.Not_Found then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Not_Found, "lease does not exist", "qm.lease.missing");
         return;
      elsif not Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "read lease for release");
         return;
      elsif Lease.Kind /= Lease_Record then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Integrity_Error, "lease identity has the wrong record kind", "qm.lease.kind");
         return;
      elsif To_String (Lease.State) /= Owner or else Lease.Generation /= Generation then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Authorization_Required, "lease ownership changed", "qm.lease.fenced");
         return;
      end if;

      Lease.Payload := To_Unbounded_String (Interfaces.Unsigned_64'Image (0));
      Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Lease);
      if Database.Status.Is_Ok (Status) then
         Status := Database.Transactions.Commit (Tx);
      else
         Database.Transactions.Rollback (Tx);
      end if;
      if Database.Status.Is_Ok (Status) then
         Result := Make_Result (Success);
      else
         Result := Database_Failure (Status, "commit lease release");
      end if;
   end Release_Lease;

   function Operation_Key (Operation : Quality_Manager.Identities.Operation_Id) return String is
     ("journal:"
      & Ada.Strings.Fixed.Trim
          (Quality_Manager.Identities.Operation_Id'Image (Operation), Ada.Strings.Both));

   function Binding_Name (Kind : Operation_Binding_Kind) return String is
     (case Kind is when Producer_Request => "request_binding", when Caller_Context => "request_context");

   function Binding_Reference (Value : String; Kind : Operation_Binding_Kind) return String is
     (Blob_Reference (Value, Binding_Name (Kind)));

   procedure Commit_Project_Onboarding
     (Item : in out Store; Project : Quality_Manager.Identities.Project_Key;
      Expected_Metadata_SHA256, Metadata_JSON, Event_Key, Event_JSON, Request_SHA256 : String;
      Result : out Operation_Result) is separate;

   procedure Read_Onboarding_Content
     (Item : in out Store; Reference : String; Payload : out Unbounded_String;
      Result : out Operation_Result) is separate;

   function Blob_Reference (Value, Domain : String) return String is
     (if Value = "" then "" else "journal-blob-v1:" & Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value ("quality-manager-journal-blob-v1"),
          Quality_Manager.Identities.Text_Value (Domain),
          Quality_Manager.Identities.Text_Value (Value)]) & ":" &
        Ada.Strings.Fixed.Trim (Value'Length'Image, Ada.Strings.Both));

   procedure Store_Blob
     (Item : in out Store; Tx : in out Database.Transactions.Transaction;
      Prefix, Value : String; Next_Id : in out Positive; Status : in out Database.Status.Result) is separate;

   procedure Read_Blob
     (Item : in out Store; Tx : in out Database.Transactions.Transaction;
      Prefix, Reference, Domain : String; Value : out Unbounded_String; Result : out Operation_Result;
      Maximum : Positive := 16_384) is separate;

   procedure Inbox_Event
     (Item : in out Store; Id : String; Save : Boolean; Data : in out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result; Stage : Boolean := False) is separate;

   procedure Graph_Generation
     (Item : in out Store; Generation : Positive; Save : Boolean;
      Data : in out Ada.Strings.Unbounded.Unbounded_String; Result : out Quality_Manager.Results.Operation_Result)
   is separate;

   procedure Put
     (Item   : in out Store;
      Value  : Stored_Entity;
      Result : out Operation_Result;
      Source_Binding : String := ""; Insert_Only : Boolean := False) is separate;

   procedure Read_Source_Binding
     (Item : in out Store; Reference : String; Payload : out Unbounded_String;
      Result : out Operation_Result) is separate;

   procedure Store_Operation_Blob
     (Item : in out Store; Tx : in out Database.Transactions.Transaction;
      Operation : Quality_Manager.Identities.Operation_Id; Kind : Operation_Binding_Kind;
      Value : String; Next_Id : in out Positive; Status : in out Database.Status.Result) is separate;

   procedure Read_Operation_Binding
     (Item : in out Store; Operation : Quality_Manager.Identities.Operation_Id;
      Kind : Operation_Binding_Kind; Value : out Unbounded_String; Result : out Operation_Result) is separate;

   procedure Prepare_Operation
     (Item           : in out Store;
      Operation      : Quality_Manager.Identities.Operation_Id;
      Operation_Kind : String;
      Intent         : String;
      External_Id    : String;
      Result         : out Operation_Result;
      Request_Binding : String := "";
      Request_Context : String := "") is separate;

   procedure Advance_Operation
     (Item           : in out Store;
      Operation      : Quality_Manager.Identities.Operation_Id;
      Expected_State : Quality_Manager.Journal.Journal_State;
      New_State      : Quality_Manager.Journal.Journal_State;
      External_Id    : String;
      Diagnostic     : String;
      Result         : out Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx     : Database.Transactions.Transaction;
      Record_Item : Stored_Entity;
      Status : Database.Status.Result;
   begin
      if not Quality_Manager.Journal.Allowed (Expected_State, New_State) then
         Result := Make_Result (Invalid_Request, "journal transition is not permitted", "qm.journal.transition");
         return;
      end if;
      Begin_Write (Item, Tx, Result);
      if Result.Kind /= Success then
         return;
      end if;
      Find_In_Transaction (Item, Tx, Operation_Key (Operation), Record_Item, Status);
      if not Database.Status.Is_Ok (Status) then
         Database.Transactions.Rollback (Tx);
         Result := Database_Failure (Status, "load journal operation");
         return;
      elsif Record_Item.Kind /= Journal_Record
        or else To_String (Record_Item.State) /= Quality_Manager.Journal.Journal_State'Image (Expected_State)
      then
         Database.Transactions.Rollback (Tx);
         Result := Make_Result (Invalid_Request, "journal state precondition failed", "qm.journal.stale");
         return;
      end if;
      Record_Item.State := To_Unbounded_String (Quality_Manager.Journal.Journal_State'Image (New_State));
      Record_Item.Payload := Record_Item.Payload & To_Unbounded_String
        (ASCII.LF & "external_id=" & External_Id & ASCII.LF & "diagnostic=" & Diagnostic);
      Record_Item.Terminal := Quality_Manager.Journal.Is_Terminal (New_State);
      Record_Item.Generation := Record_Item.Generation + 1;
      Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Record_Item);
      if Database.Status.Is_Ok (Status) then
         Status := Database.Transactions.Commit (Tx);
      else
         Database.Transactions.Rollback (Tx);
      end if;
      Result :=
        (if Database.Status.Is_Ok (Status)
         then Make_Result (Success)
         else Database_Failure (Status, "advance journal operation"));
   end Advance_Operation;

   procedure Recovery_Entries
     (Item    : in out Store;
      Entries : out Entity_Vectors.Vector;
      Maximum : Positive;
      Result  : out Operation_Result) is
      Guard : Serialization (Item.Gate'Access);
      pragma Unreferenced (Guard);
      Tx     : Database.Transactions.Transaction;
      Cursor : Entity_Tables.Cursor;
      Status : Database.Status.Result;
   begin
      Entries.Clear;
      Begin_Read (Item, Tx, Result);
      if Result.Kind /= Success then
         return;
      end if;
      Status := Entity_Tables.Scan
        (Tx, Item.DB, Item.Table,
         Database.Predicates.Column_Equals
           (1, Database.Values.From_Text (Encode (Image (Journal_Record)))),
         Cursor);
      while Database.Status.Is_Ok (Status) and then Entity_Tables.Has_Element (Cursor) loop
         declare
            Record_Item : constant Stored_Entity := Entity_Tables.Element (Cursor);
            State : Quality_Manager.Journal.Journal_State;
         begin
            begin
               State := Quality_Manager.Journal.Journal_State'Value (To_String (Record_Item.State));
            exception
               when Constraint_Error =>
                  Database.Transactions.Rollback (Tx);
                  Result := Make_Result
                    (Incompatible_Contract, "unknown persisted journal state", "qm.journal.state");
                  return;
            end;
            if not Quality_Manager.Journal.Is_Terminal (State) then
               if Natural (Entries.Length) = Maximum then
                  Database.Transactions.Rollback (Tx);
                  Result := Make_Result
                    (Integrity_Error, "journal recovery limit exceeded", "qm.journal.limit");
                  return;
               end if;
               Entries.Append (Record_Item);
            end if;
         end;
         Status := Entity_Tables.Next
           (Tx, Item.DB, Item.Table,
            Database.Predicates.Column_Equals
              (1, Database.Values.From_Text (Encode (Image (Journal_Record)))),
            Cursor);
      end loop;
      Database.Transactions.Rollback (Tx);
      Result :=
        (if Database.Status.Is_Ok (Status)
         then Make_Result (Success)
         else Database_Failure (Status, "scan journal recovery entries"));
   end Recovery_Entries;

   overriding procedure Finalize (Item : in out Store) is
      Ignored : Operation_Result;
   begin
      Close (Item, Ignored);
   end Finalize;
end Quality_Manager.Storage;
