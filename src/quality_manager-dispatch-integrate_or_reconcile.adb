with Quality_Manager.Integration_Contracts;

separate (Quality_Manager.Dispatch)
procedure Integrate_Or_Reconcile
  (Store : in out Quality_Manager.Storage.Store; Runner : Quality_Manager.Integrations.Runner.Adapter;
   Journal_Operation : Quality_Manager.Identities.Operation_Id; Project_Resource, Lease_Owner : String;
   Expected_Lease_Generation, New_Lease_Generation, Lease_Expires_At : Interfaces.Unsigned_64;
   Request : Quality_Manager.Integrations.Runner.Execution_Request;
   Snapshot : out Quality_Manager.Integrations.Runner.Task_Snapshot; Result : out Operation_Result) is
   package C renames Quality_Manager.Integration_Contracts;
   Payload : Unbounded_String;
   Context : Quality_Manager.Integration_Contexts.Context;
   Outcome : Quality_Manager.Integrations.Runner.Qualified_Outcome;

   function Matches_Request return Boolean is
     (Context.Native (C.Project_Directory) = Request.Project_Path
      and then Context.Native (C.Task_Id) = Request.Task_Id
      and then Context.Native (C.Task_Revision) = Request.Expected_Task_Revision
      and then Context.Native (C.Project) = Request.Expected_Project_Identity
      and then Context.Native (C.Execution_Operation) = Request.Operation_Id
      and then Context.Native (C.Execution_Policy) = Request.Execution_Policy
      and then Context.Native (C.Baseline) = Request.Expected_Source_Fingerprint);
begin
   Snapshot := (others => <>);
   if Journal_Operation = 0 or else Project_Resource = "" or else Lease_Owner = ""
     or else Length (Request.Operation_Id) = 0
   then
      Result := Make_Result
        (Invalid_Request, "integration coordination identity is incomplete", "qm.integration.identity");
      return;
   end if;
   Quality_Manager.Storage.Read_Integration_Context (Store, Operation_Name (Journal_Operation), Payload, Result);
   if Result.Kind = Not_Found then
      Result := Make_Result (Not_Ready, "legacy integration cannot replace independent preparation",
                             "qm.integration.preparation");
   end if;
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Integration_Contexts.Decode (To_String (Payload), Context, Result);
   if Result.Kind /= Success then return; end if;
   if not Matches_Request or else To_String (Context.Native (C.Lease_Resource)) /= Project_Resource
     or else To_String (Context.Native (C.Lease_Owner)) /= Lease_Owner
     or else Interfaces.Unsigned_64'Value (To_String (Context.Native (C.Fence))) /= Expected_Lease_Generation
     or else New_Lease_Generation /= Expected_Lease_Generation or else Lease_Expires_At <= Producer_Time
   then
      Result := Make_Result (Stale_Evidence, "integration must retain the exact qualified request and fence",
                             "qm.integration.qualified-request");
      return;
   end if;
   Integrate_Qualified (Store, Runner, Context, Producer_Time, Outcome, Result);
   Snapshot := Outcome.Snapshot;
end Integrate_Or_Reconcile;
