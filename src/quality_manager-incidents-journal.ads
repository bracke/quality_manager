--  Private, single-writer incident stream per service and project. The
--  coordinator store may be unavailable when the observer records a fault.
package Quality_Manager.Incidents.Journal is
   function Load (Directory, Parent : String) return Incident;
   --  Read the last durable event. Absence means no recorded failure.
   procedure Append (Directory : String; Event : Incident);
   --  Commit the immutable event before replacing the stream head.
   procedure Checkpoint (Directory, Cursor : String);
   --  Advance only after the associated observation has reached storage.
   procedure Propose (Directory : String; Event : Incident; Data : String);
   --  Publish a bounded advisory proposal against the current event.
   procedure Record_Report (Directory, Parent, Inputs, Report : String);
   --  Mark a prerequisite as available. This cannot close an incident.
   function Reported (Directory : String; Event : Incident; Inputs, Report : String) return Boolean;
end Quality_Manager.Incidents.Journal;
