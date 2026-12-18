with Quality_Manager.Health;

separate (Quality_Manager_Test_Suite)
procedure Test_Health (Item : in out Fixture) is
   pragma Unreferenced (Item);
   use Quality_Manager.Health;
   package R renames Quality_Manager.Results;
   Policy : Quality_Manager.Config.Production_Options;
   Id : constant Unbounded_String := To_Unbounded_String (String'(1 .. 64 => 'a'));
   Value : Snapshot :=
     (1, To_Unbounded_String ("deployment"), To_Unbounded_String ("store"), [others => (Available, 100, Id)]);
   function Check (Now : Seconds := 110) return Report is (Evaluate (Policy, "store", Now, Value));
   Outcome : Report;
begin
   Assert (Check.Result.Kind = R.Invalid_Request, "unvalidated policy");
   Policy.Validated := True;
   Policy.Deployment_Identity := Value.Deployment;
   Value.Version := 2;
   Assert (Check.Result.Kind = R.Incompatible_Contract, "version");
   Value.Version := 1;
   Value.Store_Id := To_Unbounded_String ("other");
   Assert (Check.Result.Kind = R.Integrity_Error and then not Check.Mutation, "store replacement");
   Value.Store_Id := To_Unbounded_String ("store");
   Assert (Check (99).Result.Kind = R.Invalid_Request, "future evidence");
   Value.Checks (Backup).Evidence := Null_Unbounded_String;
   Assert (Check.Result.Kind = R.Invalid_Request, "missing evidence");
   Value.Checks (Backup).Evidence := Id;
   Assert (Check (159).Status = Healthy and then Check.Mutation, "valid health");
   Assert (Check (160).Status = Unsafe and then not Check (160).Independent_Assessment, "expiry boundary");
   for Part in Component loop
      Value.Checks (Part).State := Failed;
      Outcome := Check;
      Assert (Outcome.Result.Kind = R.Success and then not Outcome.Mutation and then Outcome.Faults (Part)
              and then Outcome.Independent_Assessment = (Part /= Assessment), Part'Image);
      Value.Checks (Part).State := Available;
   end loop;
   Value.Checks (Model).State := Failed;
   Assert (Check.Status = Degraded and then Check.Independent_Assessment, "model outage");
   Value.Checks (Coordinator).State := Unknown;
   Assert (Check.Status = Unavailable, "coordinator unknown");
   Value.Checks (State_Integrity).State := Failed;
   Assert (Check.Status = Unsafe and then not Check.Mutation, "integrity takes precedence");
end Test_Health;
