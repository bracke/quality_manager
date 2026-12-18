package body Quality_Manager.Resources.Estimates is
   use Results;
   use type Amount;

   function Evaluate
     (Policy : Config.Production_Options; Value : Snapshot; Root, Model_Id : String;
      Now : Amount; Work : Work_Class; Scratch : Measurement; Workers : Positive) return Estimate
   is
      MiB : constant Amount := 1_048_576;
      Memory_Floor : constant Amount := Amount (Policy.Minimum_Memory_MiB) * MiB;
      Disk_Floor : constant Amount := Amount (Policy.Minimum_Disk_MiB) * MiB;
      Base : constant Positive :=
        (case Work is
            when Assessment => Policy.Assessment_Memory_MiB,
            when Proof => Policy.Proof_Memory_MiB,
            when Agent => Policy.Agent_Memory_MiB);
      Cost : constant Amount := Amount (Base) * MiB;
      Limit : constant Amount := Amount (Policy.Maximum_CPU_Percent);
      Count : constant Amount := Value.Processors.Value;
      Room : Amount;
      Answer : Estimate;
      function Refuse (Kind : Result_Kind; Reason : String) return Estimate is
        ((Result => Make_Result (Kind, Reason), others => <>));
   begin
      Answer.Result := Validate (Value, Root, Model_Id);
      if Answer.Result.Kind /= Success then
         return Answer;
      elsif not Policy.Validated or else not Policy.Resource_Admission_Enabled or else Limit > 100
        or else Policy.Resource_Sampling_Seconds > 3_600 or else (Work = Agent) /= (Model_Id /= "")
      then
         return Refuse (Invalid_Request, "invalid capacity policy or workload identity");
      elsif Now < Value.Observed or else Now - Value.Observed > Amount (Policy.Resource_Sampling_Seconds) then
         return Refuse (Stale_Evidence, "defer until a current host sample is available");
      elsif not Value.Memory.Known or else not Value.Disk.Known or else not Value.Processors.Known
        or else not Value.CPU_Percent.Known or else not Scratch.Known
        or else (Work = Agent and then not Value.Model_Bytes.Known)
      then
         return Refuse (Not_Ready, "defer for unknown resource demand or capacity");
      elsif Value.Model_Bytes.Value > Amount'Last - Cost then
         return Refuse (Resource_Limit, "defer for unrepresentable memory demand");
      end if;
      Answer.Required := (Cost + Value.Model_Bytes.Value, Scratch.Value, Amount (Workers));
      Room := Limit - Amount'Min (Limit, Value.CPU_Percent.Value);
      Answer.Available :=
        (Value.Memory.Value - Amount'Min (Memory_Floor, Value.Memory.Value),
         Value.Disk.Value - Amount'Min (Disk_Floor, Value.Disk.Value),
         Count / 100 * Room + (Count mod 100) * Room / 100);
      if Policy.Prefer_Interactive and then Answer.Available.CPU = Count then
         Answer.Available.CPU := Count - 1;
      end if;
      if Answer.Required.Memory > Answer.Available.Memory then
         Answer.Result := Make_Result (Resource_Limit, "defer for available memory");
      elsif Value.Disk.Value < Disk_Floor or else Scratch.Value > Answer.Available.Disk then
         Answer.Result := Make_Result (Resource_Limit, "defer for workspace disk space");
      elsif Amount (Workers) > Answer.Available.CPU then
         Answer.Result := Make_Result (Resource_Limit, "defer for CPU utilization");
      end if;
      return Answer;
   end Evaluate;
end Quality_Manager.Resources.Estimates;
