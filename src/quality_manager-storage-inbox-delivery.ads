--  Durable intent and outcome journal per notification and transport.
package Quality_Manager.Storage.Inbox.Delivery is
   type Channel is (Local_Journal, Desktop, SMTP, HTTPS);
   --  @enum Local_Journal Coordinator-local delivery.
   --  @enum Desktop Optional desktop adapter.
   --  @enum SMTP Optional mail adapter.
   --  @enum HTTPS Optional web adapter.

   Maximum_Attempts : constant := 3;
   subtype Timestamp is Long_Long_Integer range 1 .. Long_Long_Integer'Last - 600;
   type Ticket is private;
   --  Single attempt identity. It grants no transport authority.

   procedure Claim
     (Item : in out Store; Id : String; Via : Channel; Now : Timestamp;
      Attempt : out Ticket; Result : out Results.Operation_Result);
   --  Persist a unique intent before attempting delivery.
   --  @param Item Writable coordinator.
   --  @param Id Existing verified inbox identity.
   --  @param Via Selected adapter.
   --  @param Now Trusted UTC seconds.
   --  @param Attempt Valid only for a newly committed intent.
   --  @param Result Refuse outstanding, delivered, early or exhausted attempts.

   procedure Finish
     (Item : in out Store; Attempt : Ticket; Delivered : Boolean; Now : Timestamp;
      Receipt : String; Result : out Results.Operation_Result);
   --  Retain an immutable outcome after the adapter returns.
   --  @param Item Coordinator holding the intent.
   --  @param Attempt Original persisted attempt.
   --  @param Delivered Confirmed outcome from the adapter.
   --  @param Now Completion time in UTC seconds.
   --  @param Receipt Nonblank adapter evidence, hashed before storage.
   --  @param Result Exact replay is safe. Contradictions fail.

   procedure Publish_Local
     (Item : in out Store; Value : Message; Now : Timestamp; Result : out Results.Operation_Result);
   --  Retain the verified inbox notice and append a redacted local coordinator journal event.
   --  @param Item Writable coordinator. No external service is contacted.
   --  @param Value Original verified observation, reused unchanged on restart.
   --  @param Now Trusted UTC seconds for the initial intent.
   --  @param Result Success requires the local event and the matching completed delivery.

   function Number (Attempt : Ticket) return Natural;
   --  @param Attempt Opaque reservation.
   --  @return Attempt ordinal, zero for refusal.

private
   type Ticket is record
      Id, Binding : Notifications.Digest := [others => ' '];
      Via : Channel := Local_Journal;
      Ordinal : Natural range 0 .. Maximum_Attempts := 0;
      Started : Timestamp := 1;
   end record;
end Quality_Manager.Storage.Inbox.Delivery;
