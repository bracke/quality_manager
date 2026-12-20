with Ada.Finalization;
with Ada.Real_Time;
with Quality_Manager.Integrations.Processes;
with Ada.Environment_Variables;
with Quality_Manager.Health.Heartbeats;
with Ada.Calendar.Conversions;
with Ada.Directories;
with Ada.IO_Exceptions;
with GNAT.SHA256;
with Hostkit.FS;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Config;
with Quality_Manager.Deployment.Evidence;
with Quality_Manager.Health;
with Quality_Manager.Maintenance.Supervised;
with Quality_Manager.Policies;
with Quality_Manager.Production;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Release_Policy;
with Quality_Manager.Resources;
with Quality_Manager.Storage;

package body Quality_Manager.Maintenance.Service is
   use Ada.Strings.Unbounded;
   use Results;
   package D renames Jsonlib.Documents;
   package M renames Maintenance.Supervised;
   package S renames Storage;
   subtype Seconds is Interfaces.Unsigned_64;
   use type Ada.Directories.File_Kind;
   use type Config.Project_Mode;
   use type D.Value_Kind;
   use type Seconds;
   Invalid : exception;

   procedure Require (Condition : Boolean) is
   begin
      if not Condition then raise Invalid; end if;
   end Require;

   function Read (Path : String) return String renames Release_Policy.Read_Regular_File;

   procedure Parse (Data, Kind : String; Count : Positive; Doc : out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Data, Doc, Error, (Max_Depth => 5, Max_Length => 65_536, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error) and then Doc.Kind (Doc.Root) = D.Object_Value
               and then (Doc.Length (Doc.Root) = Count
                        or else (Kind = "supervised-request" and then Doc.Length (Doc.Root) in 20 .. 21))
               and then Doc.Has_Member (Doc.Root, "schema_version")
               and then Doc.Has_Member (Doc.Root, "kind")
               and then Doc.Kind (Doc.Member (Doc.Root, "schema_version")) = D.Integer_Value
               and then Doc.As_Integer (Doc.Member (Doc.Root, "schema_version")) = 1
               and then Doc.Kind (Doc.Member (Doc.Root, "kind")) = D.String_Value
               and then Doc.As_String (Doc.Member (Doc.Root, "kind")) = Kind);
   end Parse;

   function Field (Doc : D.Document; Name : String; Kind : D.Value_Kind) return D.Node is
   begin
      Require (Doc.Has_Member (Doc.Root, Name) and then Doc.Kind (Doc.Member (Doc.Root, Name)) = Kind);
      return Doc.Member (Doc.Root, Name);
   end Field;

   function Text (Doc : D.Document; Name : String) return String is
      Value : constant String := Doc.As_String (Field (Doc, Name, D.String_Value));
   begin
      Require (Value'Length in 1 .. 4_096 and then (for all Ch of Value => Ch >= ' ' and Ch /= ASCII.DEL));
      return Value;
   end Text;

   function Number (Doc : D.Document; Name : String) return Seconds is
      Value : constant Long_Long_Integer := Doc.As_Integer (Field (Doc, Name, D.Integer_Value));
   begin
      Require (Value >= 0);
      return Seconds (Value);
   end Number;

   procedure Decode (Data : String; Value : out M.Request) is
      Doc : D.Document;
      function Get (Name : String) return M.Text is (To_Unbounded_String (Text (Doc, Name)));
   begin
      Parse (Data, "supervised-request", 18, Doc);
      if Text (Doc, "action") in "resume-planning" | "reconcile-failure" then
         if Text (Doc, "action") = "reconcile-failure" then
            Require (Doc.Length (Doc.Root) = 21);
            Value.Operation := M.Reconcile_Failure;
            Value.Failed_Run := Positive (Number (Doc, "run"));
         else
            Require (Doc.Length (Doc.Root) = 20);
            Value.Operation := M.Resume_Planning;
         end if;
         Value.Work_Id := Get ("work");
         Value.Work_Generation := Number (Doc, "generation");
      else
         Require (Doc.Length (Doc.Root) = 18 and then Text (Doc, "action") = "assess-and-plan");
         Value.Operation := M.Assess_And_Plan;
      end if;
      Value.Project := (Get ("database"), Positive (Number (Doc, "project")), Get ("path"));
      Value.Coordinator := Get ("coordinator");
      Value.Deployment_Id := Get ("deployment");
      Value.Config_SHA256 := Get ("config_sha256");
      Value.Inspection := Get ("inspection");
      Value.Policy_SHA256 := Get ("effective_policy");
      Value.Native_Id := Get ("native");
      Value.Source := Get ("source");
      Value.Policy := Get ("policy");
      Value.Toolchain := Get ("toolchain");
      Value.Revision := Number (Doc, "revision");
      Value.Issued := Number (Doc, "issued");
      Value.Expires := Number (Doc, "expires");
      Require (M.Document (Value) /= "");
   end Decode;

   procedure Observe
     (Data, Job : String; Value : M.Request; Checks : out Health.Snapshot; Cost : out S.Capacity_Request) is
      Doc : D.Document;
      function Measure (Name : String) return Resources.Measurement is ((True, Number (Doc, Name)));
   begin
      Parse (Data, "supervised-observations", 25, Doc);
      Require (Text (Doc, "job") = Job and then Text (Doc, "root") = Value.Project.Canonical_Path);
      Checks.Version := 1;
      Checks.Deployment := Value.Deployment_Id;
      Checks.Store_Id := Value.Coordinator;
      for Part in Health.Component loop
         declare
            Evidence : constant String := Text (Doc, Part'Image);
         begin
            Require (Production.Hex (Evidence));
            declare
               State : constant String := Text (Doc, Part'Image & "_state");
            begin
               Require (State in "available" | "failed" | "unknown");
               Checks.Checks (Part) :=
                 (Health.Condition'Value (State), Number (Doc, "observed"), To_Unbounded_String (Evidence));
            end;
         end;
      end loop;
      Cost.Root := Value.Project.Canonical_Path;
      Cost.Workers := Positive (Number (Doc, "workers"));
      Cost.Scratch := Measure ("scratch");
      Cost.Observation := (Version => 1, Root => Cost.Root, Model_Id => Value.Model_Id,
                           Observed => Number (Doc, "observed"), Memory => Measure ("memory"),
                           Disk => Measure ("disk"), Processors => Measure ("processors"),
                           CPU_Percent => Measure ("cpu"), Model_Bytes => <>);
   end Observe;

   procedure Tick
     (Config_Path, Evidence_Path, Policy_Path, Pin : String; Result : out Results.Operation_Result) is
      Policy : D.Document;
      Settings : Config.Settings;
      Observed : Deployment.Observation;
      Alerts : S.Store;
      Closed : Operation_Result;
      function Binding return String is
        (GNAT.SHA256.Digest (GNAT.SHA256.Digest (Read (Config_Path)) & GNAT.SHA256.Digest (Read (Evidence_Path))
                            & GNAT.SHA256.Digest (Read (Policy_Path))));
      function Now return Seconds is
        (Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));

      procedure Await_Request
        (Path, Grant, Public_Path, Key : String; Status : out Operation_Result;
         Expires : Seconds := Seconds'Last) is
      begin
         Status := Make_Result (Success);
         --  A detached grant can precede the request. Allow the independent
         --  observer to sample this invocation before publishing the request last.
         if Ada.Environment_Variables.Exists ("INVOCATION_ID") and then not Ada.Directories.Exists (Path)
           and then not Hostkit.FS.Is_Link (Path) and then Ada.Directories.Exists (Grant)
         then
            Release_Artifacts.Verify_Exact (Grant, Public_Path, Key, GNAT.SHA256.Digest (Read (Grant)), Status);
            if Status.Kind /= Success then return; end if;
            --  Collection can overlap a slow model probe. Never extend grant validity.
            for Attempt in 1 .. 900 loop
               exit when Now >= Expires;
               exit when Ada.Directories.Exists (Path) or else Hostkit.FS.Is_Link (Path);
               if (Attempt - 1) mod (10 * Settings.Production.Health_Sampling_Seconds) = 0 then
                  Health.Heartbeats.Publish
                    (To_String (Settings.Production.State_Directory), Ada.Environment_Variables.Value ("INVOCATION_ID"),
                     Text (Policy, "deployment_identity"), Text (Policy, "coordinator_identity"), Pin, Status);
                  if Status.Kind /= Success then return; end if;
               end if;
               delay 0.1;
            end loop;
            Require (Ada.Directories.Exists (Path));
         end if;
      end Await_Request;

      function Queued (Directory, Path, Grant, Public_Path, Key : String) return Boolean is
      begin
         Require (Production.Hex (Key) and then GNAT.SHA256.Digest (Read (Public_Path)) = Key
                  and then Ada.Directories.Exists (Directory)
                  and then Hostkit.FS.Canonical_Path (Directory) = Directory
                  and then Ada.Directories.Kind (Directory) = Ada.Directories.Directory);
         Await_Request (Path, Grant, Public_Path, Key, Result);
         if Result.Kind /= Success then return False; end if;
         if not Ada.Directories.Exists (Path) and then not Hostkit.FS.Is_Link (Path) then
            Result := Make_Result (Success, "supervised assessment and planning active, no signed request queued");
            return False;
         end if;
         return True;
      end Queued;

      procedure Process (Directory, Public_Path, Key : String) is
         Path : constant String := Directory & "/request.json";
         Grant : constant String := Directory & "/grant";
         Intent : constant String := Directory & "/intent.json";
         Early : constant Boolean := Ada.Directories.Exists (Intent) or else Hostkit.FS.Is_Link (Intent);
         Snapshot : constant String := Directory & "/observations.json";
         Value : M.Request;
         Checks : Health.Snapshot;
         Cost : S.Capacity_Request;

         procedure Collect
           (Reading : out Health.Snapshot; Demand : out S.Capacity_Request; Status : out Operation_Result)
         is
            Final_Request : M.Request;
         begin
            --  The intent can start inspection only. The final request must still be published last.
            Await_Request (Path, Grant, Public_Path, Key, Status, Value.Expires);
            if Status.Kind /= Success then return; end if;
            Decode (Read (Path), Final_Request);
            Require (M.Document (Final_Request) = M.Document (Value) and then Pin = Binding);
            declare
               Bytes : constant String := Read (Snapshot);
            begin
               Release_Artifacts.Verify_Exact (Snapshot, Public_Path, Key, GNAT.SHA256.Digest (Bytes), Status);
               if Status.Kind /= Success then return; end if;
               Observe (Bytes, GNAT.SHA256.Digest (M.Document (Value)), Value, Reading, Demand);
               --  Keep the independent inbox available until the observer has finished reading it.
               S.Open (Alerts, To_String (Settings.Production.State_Directory) & "/supervisor.db", True, Status);
            end;
         exception
            when Invalid | Constraint_Error | Ada.IO_Exceptions.Data_Error | Ada.IO_Exceptions.Name_Error
              | Ada.IO_Exceptions.Use_Error =>
               Status := Make_Result (Integrity_Error, "invalid signed observation or final request");
         end Collect;

         --  A timer may run again before the operator archives the signed files.
         --  A verified cycle acknowledges receipt only. Never dispatch an expired request.
         procedure Check_Consumed (Job : String) is
            use type S.Record_Kind;
            use type M.Action;
            DB : S.Store;
            Row : S.Stored_Entity;
            Final_Request : M.Request;
            Status : Operation_Result;
         begin
            Require (Value.Operation = M.Assess_And_Plan and then Pin = Binding);
            Decode (Read (Path), Final_Request);
            Require (M.Document (Final_Request) = M.Document (Value));
            declare
               Bytes : constant String := Read (Snapshot);
            begin
               Release_Artifacts.Verify_Exact (Snapshot, Public_Path, Key, GNAT.SHA256.Digest (Bytes), Result);
               if Result.Kind /= Success then return; end if;
               Observe (Bytes, Job, Value, Checks, Cost);
            end;
            S.Open (DB, To_String (Settings.Coordinator_Database), False, Result, Require_Existing => True);
            if Result.Kind /= Success then return; end if;
            if S.Identity (DB) = Value.Coordinator then
               S.Read (DB, "cycle:" & Job, Row, Status);
            else
               Status := Make_Result (Integrity_Error, "coordinator identity mismatch");
            end if;
            S.Close (DB, Result);
            if Result.Kind /= Success then return; end if;
            Require (Status.Kind = Success and then Row.Kind = S.Cycle_Record
                     and then Row.Terminal and then Row.State = "VERIFIED");
            Result := Make_Result (Success, "signed assessment cycle already completed");
         end Check_Consumed;

         Pending : constant String := (if Early then Intent else Path);
      begin
         if not Queued (Directory, Pending, Grant, Public_Path, Key) then return; end if;
         Decode (Read (Pending), Value);
         Require (Value.Coordinator = Text (Policy, "coordinator_identity")
                  and then Value.Deployment_Id = Settings.Production.Deployment_Identity
                  and then Value.Config_SHA256 = GNAT.SHA256.Digest (Read (Config_Path))
                  and then Value.Inspection = Deployment.Fingerprint (Observed)
                  and then Value.Expires - Value.Issued <= Number (Policy, "maximum_grant_seconds"));
         declare
            Job : constant String := GNAT.SHA256.Digest (M.Document (Value));
         begin
            Release_Artifacts.Verify_Exact (Grant, Public_Path, Key, Job, Result);
            if Result.Kind /= Success then return; end if;
            if Now >= Value.Expires then
               Check_Consumed (Job);
               return;
            end if;
            if not Early then
               Collect (Checks, Cost, Result);
               if Result.Kind /= Success then return; end if;
            end if;
         end;
         Require (Pin = Binding and then
           Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock))
             in Value.Issued .. Value.Expires - 1);
         declare
            package P renames Integrations.Processes;
            use type P.Cancellation_Check;
            use type Ada.Real_Time.Time;
            Prior : constant P.Cancellation_Check := P.Current_Fence;
            type Restore_Fence is new Ada.Finalization.Limited_Controlled with null record;
            overriding procedure Finalize (Item : in out Restore_Fence) is
               pragma Unreferenced (Item);
            begin
               P.Set_Fence (Prior);
            end Finalize;
            Guard : Restore_Fence;
            pragma Unreferenced (Guard);
            Next : Ada.Real_Time.Time := Ada.Real_Time.Clock;
            Invocation : constant String := Ada.Environment_Variables.Value ("INVOCATION_ID", "");
            function Progress return Boolean is
               Status : Operation_Result;
            begin
               if Prior /= null and then not Prior.all then return False; end if;
               if Ada.Real_Time.Clock >= Next then
                  Health.Heartbeats.Publish
                    (To_String (Settings.Production.State_Directory), Invocation,
                     To_String (Value.Deployment_Id), To_String (Value.Coordinator), Pin, Status);
                  if Status.Kind /= Success then return False; end if;
                  Next := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (Settings.Production.Health_Sampling_Seconds);
               end if;
               return True;
            end Progress;
         begin
            --  Renew while polling a bounded owner process or advancing between plan tasks.
            --  A stalled event loop cannot renew through a background task.
            if Invocation /= "" then P.Set_Fence (Progress'Unrestricted_Access); end if;
            if Early then
               M.Run (Value, Config_Path, Evidence_Path, Grant, Public_Path, Key, Policies.Initial_Maximum,
                      Checks, Cost, Alerts, Result, Collect'Access);
            else
               M.Run (Value, Config_Path, Evidence_Path, Grant, Public_Path, Key, Policies.Initial_Maximum,
                      Checks, Cost, Alerts, Result);
            end if;
         end;
      end Process;
   begin
      begin
         Require (Production.Hex (Pin) and then Pin = Binding);
         Parse (Read (Policy_Path), "deployment-installation-policy", 10, Policy);
         Require (not Policy.As_Boolean (Field (Policy, "activation", D.Boolean_Value))
                  and then Text (Policy, "evidence_sha256") = GNAT.SHA256.Digest (Read (Evidence_Path)));
         Config.Load_Production (Config_Path, Text (Policy, "deployment_identity"), Settings, Result);
         if Result.Kind /= Success then return; end if;
         Require (Settings.Production.Global_Mode = Config.Supervised
                  and then Settings.Production.Root = Text (Policy, "root"));
         Deployment.Evidence.Inspect (Settings, Evidence_Path, Observed, Result);
         if Result.Kind /= Success then return; end if;
         Require (Deployment.Accepted (Observed) and then Binding = Pin);
         if Ada.Environment_Variables.Exists ("INVOCATION_ID") then
            Health.Heartbeats.Publish
              (To_String (Settings.Production.State_Directory), Ada.Environment_Variables.Value ("INVOCATION_ID"),
               Text (Policy, "deployment_identity"), Text (Policy, "coordinator_identity"), Pin, Result);
            if Result.Kind /= Success then return; end if;
         end if;
         Process (To_String (Settings.Production.State_Directory) & "/supervision",
                  Text (Policy, "operator_public_key"), Text (Policy, "operator_public_key_sha256"));
      exception
         when Invalid | Constraint_Error | Ada.IO_Exceptions.Data_Error | Ada.IO_Exceptions.Name_Error
            | Ada.IO_Exceptions.Use_Error =>
            Result := Make_Result (Integrity_Error, "invalid supervised deployment, request or observations");
      end;
      if S.Is_Open (Alerts) then
         S.Close (Alerts, Closed);
         if Closed.Kind /= Success then Result := Closed; end if;
      end if;
   end Tick;
end Quality_Manager.Maintenance.Service;
