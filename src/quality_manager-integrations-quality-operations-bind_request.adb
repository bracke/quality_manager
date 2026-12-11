separate (Quality_Manager.Integrations.Quality.Operations)
procedure Bind_Request
  (Item : Adapter; Project : Positive; Operation, Attempt, Profile : String;
   Value : out Binding; Result : out Operation_Result) is
   Args : Processes.String_Vectors.Vector;
   Response : JSON_CLI.Response;
begin
   Value := (others => <>);
   Args.Append (To_Unbounded_String ("--project"));
   Args.Append (To_Unbounded_String (Number (Project)));
   Args.Append (To_Unbounded_String ("--operation"));
   Args.Append (To_Unbounded_String (Operation));
   Args.Append (To_Unbounded_String ("--attempt"));
   Args.Append (To_Unbounded_String (Attempt));
   Invoke (Item, "request", Args, Profile, Response);
   Result := Response.Status;
   if Result.Kind /= Success then return; end if;
   Decode_Request (To_String (Response.Document), Value, Result);
   if Result.Kind = Success and then
     (To_String (Value.Fields (Operation_Field)) /= Operation
      or else To_String (Value.Fields (Project_Field)) /= Number (Project)
      or else To_String (Value.Fields (Attempt_Field)) /= Attempt)
   then
      Value := (others => <>);
      Result := Make_Result (Incompatible_Contract, "producer bound a different request", "qm.quality.binding");
   end if;
end Bind_Request;
