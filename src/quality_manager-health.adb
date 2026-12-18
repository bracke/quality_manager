with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package body Quality_Manager.Health is
   use Results;
   use type Seconds;
   function Evaluate
     (Policy : Config.Production_Options; Expected_Store : String; Now : Seconds;
      Value : Snapshot) return Report
   is
      Answer : Report;
      function Reject (Kind : Result_Kind; Reason : String) return Report is
        ((Result => Make_Result (Kind, Reason), others => <>));
   begin
      if Value.Version /= 1 then
         return Reject (Incompatible_Contract, "unsupported health snapshot");
      elsif not Policy.Validated or else Policy.Health_Sampling_Seconds > 3_600
        or else Policy.Unresponsive_Seconds <= Policy.Health_Sampling_Seconds
        or else Policy.Unresponsive_Seconds > 86_400 or else Now = 0
      then
         return Reject (Invalid_Request, "invalid health sampling policy");
      elsif Length (Policy.Deployment_Identity) = 0 or else Value.Deployment /= Policy.Deployment_Identity
        or else Expected_Store = "" or else Value.Store_Id /= Expected_Store
      then
         return Reject (Integrity_Error, "health snapshot identity mismatch");
      end if;
      for Part in Component loop
         declare
            Check : Reading renames Value.Checks (Part);
            Id : constant String := To_String (Check.Evidence);
         begin
            if Check.Observed = 0 or else Check.Observed > Now or else Id'Length /= 64
              or else (for some Ch of Id => Ch not in 'a' .. 'f' | '0' .. '9')
            then
               return Reject (Invalid_Request, "missing or invalid health evidence for " & Part'Image);
            end if;
            Answer.Faults (Part) := Check.State /= Available
              or else Now - Check.Observed >= Seconds (Policy.Unresponsive_Seconds);
         end;
      end loop;
      Answer.Independent_Assessment := not Answer.Faults (Assessment);
      Answer.Status :=
        (if Answer.Faults (State_Integrity) then Unsafe
         elsif Answer.Faults (Coordinator) then Unavailable
         elsif (for some Fault of Answer.Faults => Fault) then Degraded
         else Healthy);
      Answer.Mutation := Answer.Status = Healthy;
      Answer.Result := Make_Result (Success);
      return Answer;
   end Evaluate;
end Quality_Manager.Health;
