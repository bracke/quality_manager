with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Interfaces;

--  Collect backup inputs while retaining all database and native project locks.
package QM_Backup_Inventory is
   use type Interfaces.Unsigned_64;
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   subtype Byte_Count is Interfaces.Unsigned_64;
   type Owner is (Coordinator, Assessment, Improvement);
   type Binding is record
      Path, Identity : Text;
   end record;
   type Bindings is array (Owner) of Binding;

   type Projects is array (Positive range <>) of Binding;

   type Role is (Coordinator_DB, Assessment_DB, Improvement_DB, Native_State,
                 Git_Objects, Configuration, Policy, Candidate_Evidence);
   subtype External_Role is Role range Git_Objects .. Candidate_Evidence;
   type Requirement is record
      Kind : External_Role;
      Path, SHA256 : Text;
   end record;
   type Requirements is array (Positive range <>) of Requirement;
   --  Independent, previously verified input closure. Each digest covers one complete file.
   --  Git reachability and candidate provenance must be established by the supplying owner.

   type Member is record
      Kind : Role;
      Directory : Boolean;
      Mode : Natural;
      Bytes : Byte_Count;
      SHA256 : Text;
   end record;
   package Members is new Ada.Containers.Indefinite_Ordered_Maps (String, Member);
   type Descriptor is record
      Identity, Snapshot : Text;
      Schema, Generation : Natural;
   end record;
   type Descriptors is array (Owner) of Descriptor;
   package Workflows is new Ada.Containers.Vectors (Positive, Descriptor);
   type Inventory is record
      Sources : Descriptors;
      Native : Workflows.Vector;
      Items : Members.Map;
      Evidence_Checked : Boolean := False;
      Verified_Exports : Natural := 0;
      Bytes : Byte_Count := 0;
   end record;
   Refused : exception;

   function Collect
     (Sources : Bindings; Registered : Projects; Required : Requirements;
      Stage : not null access procedure (Path, Name : String; Expected : Member);
      Maximum_Items : Positive := 100_000;
      Maximum_Bytes : Byte_Count := 64 * 1_024 ** 3) return Inventory;
   --  Enumerate, stage and recheck all inputs before releasing the holds.
   --  @param Sources Absolute paths and expected owner identities.
   --  @param Registered One to 64 distinct registered native projects in caller-defined order.
   --  @param Required Ordered non-database inputs, including at least one of each external role.
   --  @param Stage Private staging callback. Verify copied bytes against Expected and discard on any failure.
   --  @param Maximum_Items Combined file and directory limit per scan.
   --  @param Maximum_Bytes Combined file byte limit per scan.
   --  @return Deterministic member inventory after the second scan agrees with the first.
   --  @exception Refused Incomplete, unsafe, mismatched, changing or excessive input.
   --  Owner acquisition and staging exceptions propagate. Staging grants no publication authority.

   function Stage_Portfolio
     (Sources : Bindings; Inputs : Requirements; Runner, Destination : String;
      Maximum_Items : Positive := 100_000;
      Maximum_Bytes : Byte_Count := 64 * 1_024 ** 3) return Inventory;
   --  Isolated staging primitive. Destination must be a new leaf inside a private directory.
   --  Inputs are independently hashed configuration and policy files. Discover projects
   --  from the held registry, verify candidate exports and check each staged Git database.
   --  On failure discard the entire leaf. Never use an incomplete directory as a recovery point.

   function Stage_Configured
     (Config_Path, Deployment, UUID_Path, Leaf : String; Sources : Bindings) return Inventory;
   --  Linux deployment entry point. Require an independently pinned filesystem UUID,
   --  a private backup directory immediately below the mount and a fresh leaf name.
   --  Database bindings must match the validated configuration and owner identities.

   package Publication is
      function Publish_Portfolio
        (Sources : Bindings; Inputs : Requirements; Runner, Parent, Leaf : String) return String;
      --  Stage and publish in an isolated private parent. Return the trusted manifest SHA-256.
      function Publish_Configured
        (Config_Path, Deployment, UUID_Path, Leaf : String; Sources : Bindings) return String;
      --  Use the configured, independently pinned destination. Never overwrite an existing point.
      function Verify (Path, Expected_SHA256 : String) return Inventory;
      --  Reopen an exact published leaf using an independently retained digest and check all bytes.
      --  @exception Refused Incomplete, substituted, extra or damaged input.
      Durability_Unknown : exception;
      --  Rename succeeded but parent sync failed. Reconcile the visible leaf before retrying.

      package Restoration is
         function Stage
           (Backup, Expected_SHA256, Runner, Destination : String; Sources : Bindings;
            Registered : Projects) return Inventory;
         --  Copy a verified recovery point to a fresh leaf in a separate private staging parent.
         --  Supply trusted original database bindings and project identities in registry order.
         --  No activation authority. Retain the original manifest digest and leaf for Recheck.
         function Configured
           (Config_Path, Deployment, UUID_Path, Leaf, Expected_SHA256, Destination : String;
            Sources : Bindings; Registered : Projects) return Inventory;
         --  Require the pinned backup volume and matching deployment bindings. Stage off that volume.
         function Recheck
           (Destination, Leaf, Expected_SHA256, Runner : String; Sources : Bindings;
            Registered : Projects) return Inventory;
         --  Reopen a rehearsal without relying on the original databases or source trees.
      end Restoration;

      package Schedule is
         subtype Timestamp is Long_Long_Integer range 1 .. Long_Long_Integer'Last;
         type Action is (Preview, Tick, Prune);
         type Outcome is (Idle, Due, Published, Proposed, Pruned, Reconciled);
         type Report is record
            State : Outcome := Idle;
            Leaf, SHA256, Approval : Text;
            Retained : Natural := 0;
         end record;
         function Configured
           (Config_Path, Deployment, UUID_Path : String; Sources : Bindings;
            Now : Timestamp; Mode : Action := Preview; Approval : String := "";
            Protected_SHA256 : String := "") return Report;
         --  Invoke Tick from the coordinator clock. Prune requires the exact preview token.
         --  Protect a separately validated restore point with Protected_SHA256.
         function Portfolio
           (Sources : Bindings; Inputs : Requirements; Runner, Parent, State : String;
            Now : Timestamp; Interval, Keep : Positive; Mode : Action := Preview;
            Approval : String := ""; Protected_SHA256 : String := "") return Report;
         --  Isolated portfolio variant with an independent, private journal directory.
      end Schedule;
   end Publication;
end QM_Backup_Inventory;
