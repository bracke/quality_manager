separate (Quality_Manager_Test_Suite)
procedure Test_Deployment_Commands (Item : in out Fixture) is
   pragma Unreferenced (Item);
   Args : Quality_Manager.CLI.Argument_Vectors.Vector;
   Options : Quality_Manager.CLI.Options;
   Result : Quality_Manager.Results.Operation_Result;
begin
   Args := ["deployment-plan", "--config", "/tmp/operator-config.json",
            "--deployment-request", "/tmp/operator-request.json",
            "--deployment-evidence", "/tmp/operator-evidence.json",
            "--deployment-policy", "/tmp/operator-policy.json", "--format", "json"];
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success,
           "explicit deployment planning must have a supported bounded CLI contract");
   Args := ["deployment-apply", "--deployment-plan", "/tmp/exported-plan.json",
            "--deployment-policy", "/tmp/operator-policy.json", "--format", "json"];
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success,
           "application requires a distinct explicit operator authorization document");
   Args.Append ("--deployment-authority");
   Args.Append ("/tmp/operator-authorization.json");
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success,
           "authorized installation consumes the exact exported immutable plan");
   Args.Replace_Element (1, "deployment-plan");
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success,
           "planning cannot consume or imply an application authorization");
   Args := ["deployment-apply", "--config", "/tmp/config", "--deployment-request", "/tmp/request",
            "--deployment-evidence", "/tmp/evidence", "--deployment-policy", "/tmp/policy",
            "--deployment-authority", "/tmp/grant"];
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success,
           "application cannot silently regenerate intent from mutable planning inputs");
   Args := ["doctor", "--deployment-request", "/tmp/request"];
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success, "deployment requests do not widen doctor authority");
   for Command of Quality_Manager.CLI.Argument_Vectors.Vector'
     (["deployment-plan", "deployment-apply"])
   loop
      for Option of Quality_Manager.CLI.Argument_Vectors.Vector'
        (["--deployment-request", "--deployment-policy", "--deployment-plan", "--deployment-authority"])
      loop
         Args := [Command, Option];
         Quality_Manager.CLI.Parse (Args, Options, Result);
         Assert (Result.Kind /= Quality_Manager.Results.Success, "missing deployment option value refuses");
         Args.Append ("relative.json");
         Quality_Manager.CLI.Parse (Args, Options, Result);
         Assert (Result.Kind /= Quality_Manager.Results.Success, "relative deployment input refuses");
      end loop;
   end loop;
   Args := ["deployment-apply", "--deployment-plan", "/tmp/plan", "--deployment-policy", "/tmp/policy",
            "--deployment-authority", "/tmp/authority", "--format", "json", "--deployment-plan", "/tmp/other"];
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success, "duplicate deployment input cannot select a second plan");
   Args := ["deployment-plan", "--deployment-request", "relative-request.json"];
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success, "relative or incomplete deployment requests refuse");
   Args := ["deployment-plan", "--config", "/tmp/config", "--deployment-request", "/tmp/request",
            "--deployment-evidence", "/tmp/evidence", "--deployment-policy", "/tmp/policy", "--activate"];
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success,
           "installation and planning never acquire an implicit production activation flag");
   Args := ["maintenance", "--config", "/tmp/config", "--deployment-policy", "/tmp/policy",
            "--deployment-evidence", "/tmp/evidence", "--supervised", GNAT.SHA256.Digest ("pin")];
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "exact supervised timer arguments accepted");
   Args.Append ("--dry-run");
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success, "supervised work cannot silently become a dry run");
   Args.Delete_Last;
   Args.Replace_Element (1, "daemon");
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success, "daemon cannot consume supervised timer inputs");
   Args.Replace_Element (1, "maintenance");
   Args.Replace_Element (Args.Last_Index, "bad");
   Quality_Manager.CLI.Parse (Args, Options, Result);
   Assert (Result.Kind /= Quality_Manager.Results.Success, "reject malformed supervised pin");
end Test_Deployment_Commands;
