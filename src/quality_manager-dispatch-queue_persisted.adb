separate (Quality_Manager.Dispatch)
procedure Queue_Persisted
  (Store   : in out Quality_Manager.Storage.Store;
   Runner  : Quality_Manager.Integrations.Runner.Adapter;
   Work_Id : String;
   Result  : out Operation_Result) is
   Work      : Quality_Manager.Storage.Schema.Work_Item;
   Mapping   : Quality_Manager.Storage.Schema.Dispatch;
   Snapshot  : Quality_Manager.Integrations.Runner.Task_Snapshot;
   Response  : Quality_Manager.Integrations.JSON_CLI.Response;
   Binding : Quality_Manager.Source_Bindings.Binding;
   procedure Load_Work is
   begin
      Quality_Manager.Storage.Decoding.Read_Work (Store, Work_Id, Work, Result);
      if Result.Kind /= Success then
         return;
      elsif Work.State not in Quality_Manager.Model.Published | Quality_Manager.Model.Queued then
         Result := Make_Result
           (Not_Ready, "published remediation is not queueable", "qm.dispatch.queue-state");
         return;
      elsif Length (Work.Planned_Source_Fingerprint) = 0 then
         Result := Make_Result
           (Stale_Evidence, "remediation has no assessed source fingerprint", "qm.dispatch.source-missing");
         return;
      end if;
      Quality_Manager.Source_Bindings.Decode (To_String (Work.Owner_Source_Binding), Binding, Result);
      if Result.Kind /= Success then
         return;
      end if;
   end Load_Work;
begin
   Load_Work;
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Storage.Decoding.Read_Active_Dispatch
     (Store, To_String (Work.Global_Remediation), Mapping, Result);
   if Result.Kind /= Success then
      return;
   elsif Mapping.Work_Id /= Work.Work_Id
     or else Mapping.Improve_Task.Plan_Id /= Work.Improve_Plan_Id
     or else Natural (Mapping.Improve_Task.Revision) /= Work.Improve_Revision
     or else Mapping.Improve_Task.Task_Id /= Work.Improve_Task_Id
   then
      Result := Make_Result
        (Integrity_Error, "published dispatch does not match persisted remediation", "qm.dispatch.mapping-drift");
      return;
   end if;
   Quality_Manager.Integrations.Runner.Inspect
     (Runner, To_String (Work.Project.Canonical_Path), To_String (Mapping.Native_Task_Id), Response);
   Quality_Manager.Integrations.Runner.Decode_Snapshot (Response, Snapshot, Result);
   if Result.Kind /= Success then
      return;
   elsif Snapshot.Task_Id /= Mapping.Native_Task_Id then
      Result := Make_Result
        (Integrity_Error, "inspected native task does not match publication", "qm.dispatch.native-task");
      return;
   elsif not Snapshot.Ready
     or else Snapshot.State /= Quality_Manager.Integrations.Runner.Ready_State
   then
      Result := Make_Result
        (Not_Ready, "published native task is not ready", "qm.dispatch.native-not-ready");
      return;
   end if;
   Quality_Manager.Source_Bindings.Check_Native
     (Binding, To_String (Work.Planned_Source_Fingerprint), To_String (Snapshot.Source_Fingerprint),
      To_String (Snapshot.Project_Identity), To_String (Snapshot.Execution_Policy), Result);
   if Result.Kind /= Success then
      return;
   end if;
   if Work.State = Quality_Manager.Model.Published then
      Quality_Manager.Storage.Transition_Work
        (Store, Work_Id, Quality_Manager.Model.Published, Quality_Manager.Model.Queued,
         "event:" & Work_Id & ":native:queued", "native task readiness confirmed",
         To_String (Mapping.Native_Task_Id), Result);
   else
      Result := Make_Result (Success);
   end if;
end Queue_Persisted;
