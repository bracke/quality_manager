with Quality_Manager.Storage.Portfolio.Scheduling;
with Ada_Quality.Candidate_Sources;
with Quality_Manager.Storage.Portfolio.Algorithms;

--  Independent mandatory observations for the Impact gate.
package Quality_Manager.Storage.Portfolio.Downstream is
   type Observation is record
      Version : Natural := 1;
      State : Qualification.Gate_State := Qualification.Missing_Evidence;
      Binding, Evidence_Id, SHA256 : Text;
      Observed_At, Valid_Until : Interfaces.Unsigned_64 := 0;
   end record;
   --  Only a trusted independent checker may supply an observation. Binding is the
   --  exact challenge received with the isolated consumer. Evidence_Id resolves
   --  the retained owner result and SHA256 covers its complete bytes.

   function Mandatory (Snapshot : Graph; Producer : Identities.Project_Key) return Algorithms.Keys.Set;
   --  All registered direct and indirect consumers, including non-production contexts.
   --  An absent producer is an error, never a proof of an empty downstream set.

   procedure Qualify
     (Item : in out Store; Generation : Positive; Database_Path : String;
      Producer : Identities.Project_Key; Subject : Ada_Quality.Candidate_Sources.View;
      Held : Scheduling.Reservation;
      Check : not null access procedure (Consumer : Vertex; Root, Binding : String; Value : out Observation);
      Packet : in out Qualification.Request; Result : out Results.Operation_Result);
   --  Derive the mandatory set from the persisted head. Run Check once per consumer
   --  outside storage transactions. A failed or unsupported check clears Impact.
   --  On success Read_Impact resolves the report. Other gates and authority are unchanged.
end Quality_Manager.Storage.Portfolio.Downstream;
