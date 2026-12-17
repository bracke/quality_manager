with Quality_Manager.Results;

--  Versioned, transport-independent notification identities.
package Quality_Manager.Notifications is
   Schema_Version : constant := 1;
   Maximum_Key_Length : constant := 256;
   Maximum_Evidence_Length : constant := 65_536;

   type Event_Kind is
     (Routine_Success, Approval_Required, Capacity_Deferred, Assessment_Failed,
      Regression_Detected, Backup_Failed, Service_Unavailable, Integrity_Failure,
      Critical_Security, Authorization_Violation, Unsafe_Integration, Attempts_Exhausted);
   --  @enum Routine_Success Successful work for a periodic summary.
   --  @enum Approval_Required A decision is pending in the owning system.
   --  @enum Capacity_Deferred Work waits for capacity.
   --  @enum Assessment_Failed Assessment could not finish.
   --  @enum Regression_Detected Verification found a regression.
   --  @enum Backup_Failed Backup creation or verification failed.
   --  @enum Service_Unavailable A supervised service is unavailable.
   --  @enum Integrity_Failure Authoritative state failed an integrity check.
   --  @enum Critical_Security A critical security incident requires immediate review.
   --  @enum Authorization_Violation A forbidden operation was detected.
   --  @enum Unsafe_Integration An integration safety check failed.
   --  @enum Attempts_Exhausted An operation has no safe retry remaining.

   type Severity is (Informational, Warning, Error, Critical);
   --  @enum Informational Periodic summary only.
   --  @enum Warning Operator attention requested.
   --  @enum Error A required operation failed.
   --  @enum Critical Availability or authoritative state is compromised.

   function Level (Kind : Event_Kind) return Severity;
   --  Map a supported event to its fixed severity.
   --  @param Kind Producer event.
   --  @return Severity independent of delivery or acknowledgement.

   function Actionable (Kind : Event_Kind) return Boolean is (Level (Kind) /= Informational);
   --  @param Kind Producer event.
   --  @return Whether this event belongs in the actionable inbox.

   subtype Digest is String (1 .. 64);
   type Notification is record
      Version : Natural := 0;
      Kind : Event_Kind := Routine_Success;
      Priority : Severity := Informational;
      Id, Evidence_Id : Digest := [others => ' '];
   end record;
   --  @field Version Zero for an uninitialized record.
   --  @field Kind Event class.
   --  @field Priority Derived severity.
   --  @field Id Stable occurrence identity.
   --  @field Evidence_Id Independent binding to the exact evidence bytes.

   procedure Define
     (Kind : Event_Kind; Owner, Subject, Occurrence, Evidence : String;
      Value : out Notification; Result : out Results.Operation_Result);
   --  @param Kind Supported event class.
   --  @param Owner Stable producer instance identity.
   --  @param Subject Qualified project or service identity.
   --  @param Occurrence Durable event key shared by retries.
   --  @param Evidence Exact nonblank bytes from the authoritative observation.
   --  @param Value Derived notification or an uninitialized record on refusal.
   --  @param Result Normalized validation outcome.

   function Verify
     (Value : Notification; Kind : Event_Kind; Owner, Subject, Occurrence, Evidence : String)
      return Results.Operation_Result;
   --  @param Value Untrusted replay.
   --  @param Kind Expected event class.
   --  @param Owner Expected producer instance.
   --  @param Subject Expected project or service.
   --  @param Occurrence Expected durable event key.
   --  @param Evidence Authoritative observation supplied independently.
   --  @return Success only for an exact match including schema and derived severity.
end Quality_Manager.Notifications;
