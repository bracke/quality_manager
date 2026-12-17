with Quality_Manager.Storage.Inbox.Delivery;

--  Store one deterministic summary of verified successes per closed UTC period.
package Quality_Manager.Storage.Inbox.Summaries is
   type Frequency is (Daily, Weekly);
   --  @enum Daily Midnight to midnight UTC.
   --  @enum Weekly Monday midnight through the following Monday, UTC.

   subtype Timestamp is Delivery.Timestamp;
   type Observation is record
      Occurred : Timestamp;
      Value : Message;
   end record;
   --  @field Occurred Authoritative event time in UTC seconds.
   --  @field Value Routine success and original evidence.

   type Batch is array (Positive range <>) of Observation;
   Maximum_Observations : constant := 10_000;

   procedure Publish
     (Item : in out Store; Interval : Frequency; Start, Now : Timestamp;
      Observations : Batch; Summary : out Text; Result : out Results.Operation_Result);
   --  Append a redacted journal summary, accepting only identical period replay.
   --  @param Item Writable coordinator.
   --  @param Interval Daily or weekly.
   --  @param Start Aligned UTC period start.
   --  @param Now Trusted cutoff after the exclusive period end.
   --  @param Observations Complete closed batch from the reporting owner.
   --  @param Summary Canonical count and evidence digest, empty on refusal.
   --  @param Result No partial summary on invalid, conflicting or missing evidence.
end Quality_Manager.Storage.Inbox.Summaries;
