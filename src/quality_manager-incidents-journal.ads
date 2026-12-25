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
   procedure Stage_Report (Directory, Parent, Inputs, Report : String);
   --  Persist the intended report before publication so a restart can reconcile an exact match.
   procedure Follow (Directory, Parent, Inputs, Report, Job : String);
   --  Bind the signed initial assessment to a current report before dispatch.
   function Following (Directory, Parent, Inputs, Report, Job : String) return Boolean;
   --  Only a dispatch linked to this incident and report may record progress.
   procedure Record_Progress (Directory, Parent, Inputs, Report, Job, Work : String; Run : Positive);
   --  Retain the first verified successor. This never approves a candidate.
   function Progressed (Directory : String; Event : Incident; Inputs, Report : String) return Boolean;
   --  Test for a verified successor of the exact preparation incident.
   procedure Observe_Verification (Directory, Job : String; Stamp : Seconds);
   --  Retain the first observation of each verified job. Replays cannot reset its age.
   function Last_Verification (Directory : String) return Seconds;
   --  Timestamp of the latest distinct verified assessment, zero if none was observed.
end Quality_Manager.Incidents.Journal;
