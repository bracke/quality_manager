with Quality_Manager.Scheduler;
with Quality_Manager.Storage.Portfolio.Algorithms;

--  Reserve the registered inputs of one queued job or retained candidate.
package Quality_Manager.Storage.Portfolio.Scheduling is
   subtype Reservation is Portfolio_Reservation;
   function Resource (Project : Identities.Project_Key) return String;
   function Resources (Snapshot : Graph; Producer : Identities.Project_Key) return Algorithms.Keys.Set;
   --  Sorted project execution keys for producer, consumers and their upstream inputs.
   function Fence (Held : Reservation) return Interfaces.Unsigned_64;
   function Work_Id (Held : Reservation) return String;

   procedure Hold_Candidate
     (Item : in out Store; Generation : Positive; Database_Path, Work, Owner : String;
      Expires, Original_Fence : Interfaces.Unsigned_64;
      Held : out Reservation; Result : out Results.Operation_Result);
   --  Preserve the ended execution lease. Claim only additional graph resources.
   --  The observation expires with these bounded leases. Do not release the original execution.

   procedure Reserve
     (Item : in out Store; Generation : Positive; Database_Path, Work, Owner : String;
      Expires : Interfaces.Unsigned_64; Held : out Reservation; Result : out Results.Operation_Result);
   --  Resume a retained candidate under a fresh set of exclusive leases.

   procedure Take_Next
     (Item : in out Store; Queue : in out Scheduler.Scheduler_Type; Generation : Positive;
      Database_Path, Owner : String; Expires : Interfaces.Unsigned_64;
      Kind : out Scheduler.Work_Resource; Held : out Reservation; Result : out Results.Operation_Result);
   --  Select by existing priority and worker limits. Preserve pending jobs on contention.

   function Binding
     (Item : in out Store; Held : Reservation; Generation : Positive; Producer : Identities.Project_Key;
      Packet : Qualification.Request) return String;
   --  Check exact work, producer, owner, graph and live fences before using the reservation.

   procedure Release (Item : in out Store; Held : in out Reservation; Result : out Results.Operation_Result);
   --  Release only this exact set. Complete the scheduler slot separately for queued work.
end Quality_Manager.Storage.Portfolio.Scheduling;
