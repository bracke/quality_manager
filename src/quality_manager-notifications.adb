with Quality_Manager.Identities;

package body Quality_Manager.Notifications is
   use Results;
   use Identities;

   function Level (Kind : Event_Kind) return Severity is
     (case Kind is
         when Routine_Success => Informational,
         when Approval_Required | Capacity_Deferred => Warning,
         when Assessment_Failed | Regression_Detected | Backup_Failed => Error,
         when Service_Unavailable | Integrity_Failure | Critical_Security | Authorization_Violation
           | Unsafe_Integration | Attempts_Exhausted => Critical);

   function Valid_Key (Key : String) return Boolean is
     (Key'Length in 1 .. Maximum_Key_Length
      and then (for all C of Key => C in '!' .. '~'));

   procedure Define
     (Kind : Event_Kind; Owner, Subject, Occurrence, Evidence : String;
      Value : out Notification; Result : out Operation_Result) is
   begin
      Value := (others => <>);
      if not Valid_Key (Owner) or else not Valid_Key (Subject) or else not Valid_Key (Occurrence) then
         Result := Make_Result (Invalid_Request, "invalid notification identity");
      elsif Evidence'Length > Maximum_Evidence_Length then
         Result := Make_Result (Resource_Limit, "notification evidence exceeds limit");
      elsif not (for some C of Evidence => C > ' ' and then C /= ASCII.DEL) then
         Result := Make_Result (Not_Ready, "missing notification evidence");
      else
         Value := (Schema_Version, Kind, Level (Kind),
                   Canonical_Digest
                     ([Text_Value ("quality_manager.notification"), Number_Value (Schema_Version),
                       Text_Value (Kind'Image), Text_Value (Owner), Text_Value (Subject), Text_Value (Occurrence)]),
                   Canonical_Digest ([Text_Value ("quality_manager.notification.evidence"), Text_Value (Evidence)]));
         Result := Make_Result (Success);
      end if;
   end Define;

   function Verify
     (Value : Notification; Kind : Event_Kind; Owner, Subject, Occurrence, Evidence : String)
      return Operation_Result is
      Expected : Notification;
      Result : Operation_Result;
   begin
      if Value.Version /= Schema_Version then
         return Make_Result (Incompatible_Contract, "unsupported notification version");
      end if;
      Define (Kind, Owner, Subject, Occurrence, Evidence, Expected, Result);
      if Result.Kind /= Success then
         return Result;
      elsif Value.Id /= Expected.Id or else Value.Kind /= Kind or else Value.Priority /= Expected.Priority then
         return Make_Result (Integrity_Error, "notification identity or severity mismatch");
      elsif Value.Evidence_Id /= Expected.Evidence_Id then
         return Make_Result (Stale_Evidence, "notification evidence changed");
      end if;
      return Result;
   end Verify;
end Quality_Manager.Notifications;
