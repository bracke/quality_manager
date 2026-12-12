separate (Quality_Manager.Dispatch)
procedure Integrate_Persisted
  (Store : in out Quality_Manager.Storage.Store; Runner : Quality_Manager.Integrations.Runner.Adapter;
   Work_Id, Lease_Owner : String; Now, Lease_Expires_At : Interfaces.Unsigned_64;
   Snapshot : out Quality_Manager.Integrations.Runner.Task_Snapshot; Result : out Operation_Result) is
   Work : Quality_Manager.Storage.Schema.Work_Item;
   Mapping : Quality_Manager.Storage.Schema.Dispatch;
   Payload : Unbounded_String;
   Context : Quality_Manager.Integration_Contexts.Context;
   Outcome : Quality_Manager.Integrations.Runner.Qualified_Outcome;

   procedure Load_Work is
   begin
      Quality_Manager.Storage.Decoding.Read_Work (Store, Work_Id, Work, Result);
      if Result.Kind /= Success then return; end if;
      if Work.State /= Quality_Manager.Model.Awaiting_Integration then
         Result := Make_Result
           (Not_Ready, "work is not awaiting qualified integration", "qm.integration.persisted-state");
         return;
      end if;
      Quality_Manager.Storage.Decoding.Read_Active_Dispatch
        (Store, To_String (Work.Global_Remediation), Mapping, Result);
      if Result.Kind /= Success then return; end if;
      if Mapping.Work_Id /= Work.Work_Id or else Mapping.Improve_Task.Plan_Id /= Work.Improve_Plan_Id
        or else Natural (Mapping.Improve_Task.Revision) /= Work.Improve_Revision
        or else Mapping.Improve_Task.Task_Id /= Work.Improve_Task_Id
      then
         Result := Make_Result
           (Integrity_Error, "integration dispatch differs from retained work", "qm.integration.mapping");
      end if;
   end Load_Work;

   procedure Load_Context is
   begin
      Quality_Manager.Storage.Read_Work_Integration_Context (Store, Work_Id, Payload, Result);
      if Result.Kind = Not_Found then
         Result := Make_Result (Not_Ready, "exact independently prepared integration context is missing",
                                "qm.integration.preparation");
      end if;
      if Result.Kind /= Success then return; end if;
      Quality_Manager.Integration_Contexts.Decode (To_String (Payload), Context, Result);
      if Result.Kind /= Success then return; end if;
      if To_String (Context.Work_Id) /= Work_Id
        or else To_String (Context.Native (Quality_Manager.Integration_Contracts.Lease_Owner)) /= Lease_Owner
      then
         Result := Make_Result (Authorization_Required, "prepared integration names another work or owner",
                                "qm.integration.prepared-owner");
      end if;
   end Load_Context;
begin
   Snapshot := (others => <>);
   if Work_Id = "" or else Lease_Owner = ""
     or else Lease_Expires_At <= Interfaces.Unsigned_64'Max (Now, Producer_Time)
   then
      Result := Make_Result
        (Invalid_Request, "persisted integration coordination is incomplete", "qm.integration.persisted-identity");
      return;
   end if;
   Load_Work;
   if Result.Kind /= Success then return; end if;
   Load_Context;
   if Result.Kind /= Success then return; end if;
   Integrate_Qualified (Store, Runner, Context, Now, Outcome, Result);
   Snapshot := Outcome.Snapshot;
end Integrate_Persisted;
