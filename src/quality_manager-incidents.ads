with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Integrations.Observations;
with Quality_Manager.Integrations.Processes;

--  Evidence only. An incident is never an assessment, a delegation or a grant.
package Quality_Manager.Incidents is
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   subtype Seconds is Interfaces.Unsigned_64;
   type Cause is (Prerequisite_Test, Build_Failure, Resource_Wait, Process_Failure,
                  Measurement_Failure, Storage_Conflict, Missing_Assessment,
                  Health_Refusal, Pending_Notifications, Unknown);
   type Stage is (Preparation, Assessment, Publication, Execution, Verification, Activation);
   type Routing is (Reproduce, Investigate, Await_Resource, Reconcile, Reassess, Remeasure);
   type Incident is record
      Parent, Inputs, Evidence, Previous : Text;
      Step : Stage := Preparation;
      Reason : Cause := Unknown;
      First, Latest, Next_Check : Seconds := 0;
      Occurrences : Natural := 0;
   end record;
   Invalid : exception;

   function Identity (Fields : String) return String;
   --  Digest of a versioned, canonical encoding.
   function Classify
     (Result : Integrations.Processes.Execution_Result;
      Observed : Integrations.Observations.Outcome) return Cause;
   function Observe
     (Prior : Incident; Parent, Inputs, Evidence : String; Step : Stage; Reason : Cause;
      Now : Seconds) return Incident;
   function Next_Action (Item : Incident) return Routing;
   function Due (Item : Incident; Parent, Inputs : String; Now : Seconds) return Boolean;
   function Encode (Item : Incident) return String;
   function Decode (Data : String) return Incident;
   --  Reject invalid identities, trailing data and noncanonical numbers.
end Quality_Manager.Incidents;
