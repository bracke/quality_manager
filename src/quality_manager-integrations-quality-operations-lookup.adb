separate (Quality_Manager.Integrations.Quality.Operations)
procedure Lookup
  (Item : Adapter; Expected : Binding; Value : out Snapshot; Result : out Operation_Result) is
   Args : Processes.String_Vectors.Vector;
   Response : JSON_CLI.Response;
begin
   Value := (others => <>);
   if Length (Expected.Document) = 0 then
      Result := Make_Result (Invalid_Request, "missing persisted assessment request", "qm.quality.binding");
      return;
   end if;
   Args.Append (To_Unbounded_String ("--operation"));
   Args.Append (Expected.Fields (Operation_Field));
   Invoke (Item, "status", Args, "", Response);
   Result := Response.Status;
   if Result.Kind /= Success then return; end if;
   Decode_Receipt (To_String (Response.Document), "status", Expected, Value, Result);
end Lookup;
