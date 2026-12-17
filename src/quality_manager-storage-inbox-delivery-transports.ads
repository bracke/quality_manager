with Quality_Manager.Config;

--  Optional outbound adapters. Call only from an independent delivery worker.
package Quality_Manager.Storage.Inbox.Delivery.Transports is
   subtype External_Channel is Channel range Desktop .. HTTPS;

   type Route is record
      Via : External_Channel;
      Driver, Destination : Text;
   end record;
   --  @field Via Desktop, SMTP or HTTPS.
   --  @field Driver Absolute executable path in a trusted installation.
   --  @field Destination Opaque routing key. Secrets stay with the adapter.

   procedure Dispatch
     (Item : in out Store; Options : Config.Production_Options; Id : String; Target : Route;
      Authorized : not null access function
        (Reference, Deployment, Coordinator, Occurrence, Evidence : String; Target : Route) return Boolean;
      Result : out Results.Operation_Result);
   --  Attempt one bounded handoff. No process runs while a storage transaction is open.
   --  @param Item Coordinator holding the verified local occurrence.
   --  @param Options Validated production settings selecting external delivery.
   --  @param Id Exact occurrence digest.
   --  @param Target Trusted adapter and destination.
   --  @param Authorized Independent operator policy verifier for this exact route and occurrence.
   --  @param Result Only an exact versioned delivery receipt succeeds.
end Quality_Manager.Storage.Inbox.Delivery.Transports;
