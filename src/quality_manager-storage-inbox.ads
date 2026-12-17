with Quality_Manager.Notifications;

--  Durable, immutable evidence for actionable occurrences.
package Quality_Manager.Storage.Inbox is
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   type Message is record
      Notice : Notifications.Notification;
      Owner, Subject, Occurrence, Evidence : Text;
   end record;
   --  @field Notice Verified version, identity and severity.
   --  @field Owner Producer instance.
   --  @field Subject Qualified target.
   --  @field Occurrence Durable event key.
   --  @field Evidence Original observation bytes.

   package Identifiers is new Ada.Containers.Vectors (Positive, Notifications.Digest);

   procedure Enqueue (Item : in out Store; Value : Message; Result : out Results.Operation_Result);
   --  Append once or verify byte-identical replay under the coordinator write lock.
   --  @param Item Writable coordinator.
   --  @param Value Producer envelope and independently supplied observation.
   --  @param Result Rejection leaves prior content unchanged.

   procedure Inspect (Item : in out Store; Id : String; Value : out Message; Result : out Results.Operation_Result);
   --  @param Item Open coordinator.
   --  @param Id Exact occurrence digest.
   --  @param Value Verified message or an empty record on failure.
   --  @param Result Missing or damaged entries are refused.

   procedure Acknowledge
     (Item : in out Store; Id, Expected_Evidence : String; Result : out Results.Operation_Result);
   --  Mark an occurrence as seen. No approval or work transition is performed.
   --  @param Item Writable coordinator.
   --  @param Id Exact occurrence digest.
   --  @param Expected_Evidence Observed evidence ID from inspection.
   --  @param Result Replays must match the original observation.

   procedure Acknowledged
     (Item : in out Store; Id : String; Seen : out Boolean; Result : out Results.Operation_Result);
   --  @param Item Open coordinator.
   --  @param Id Exact occurrence digest.
   --  @param Seen True only for a validated receipt.
   --  @param Result Verification outcome.

   procedure Pending
     (Item : in out Store; Ids : out Identifiers.Vector; Maximum : Positive; Result : out Results.Operation_Result);
   --  @param Item Open coordinator.
   --  @param Ids Verified actionable occurrences in insertion order.
   --  @param Maximum Fail without partial output above this bound.
   --  @param Result Status of the entire scan.
end Quality_Manager.Storage.Inbox;
