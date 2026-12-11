separate (Quality_Manager.Integrations.Quality.Operations)
procedure Capabilities (Item : Adapter; Result : out Operation_Result) is
   Args : Processes.String_Vectors.Vector;
   Response : JSON_CLI.Response;
   Doc : Document;
   Commands : Node;
begin
   Invoke (Item, "capabilities", Args, "", Response);
   Result := Response.Status;
   if Result.Kind /= Success then return; end if;
   Parse (To_String (Response.Document), Doc);
   Require (Doc.Length (Doc.Root) = 11);
   Require (Text (Doc, Doc.Root, "kind") = "assessment-operation-capabilities");
   Require (Text (Doc, Doc.Root, "command") = "capabilities");
   Require (Doc.As_Integer (Field (Doc, Doc.Root, "database_schema_version", Integer_Value)) = 8);
   Require (Doc.As_Boolean (Field (Doc, Doc.Root, "registered_source", Boolean_Value)));
   Require (not Doc.As_Boolean (Field (Doc, Doc.Root, "candidate_source", Boolean_Value)));
   Require (Doc.As_Integer (Field (Doc, Doc.Root, "maximum_lease_seconds", Integer_Value)) = 3_600);
   Require (Doc.As_Integer (Field (Doc, Doc.Root, "request_maximum_bytes", Integer_Value)) = 16_384);
   Require (Text (Doc, Doc.Root, "unsigned_64_encoding") = "canonical-decimal-string");
   Commands := Field (Doc, Doc.Root, "commands", Array_Value);
   Require (Doc.Length (Commands) = 6);
   declare
      Expected : constant array (Positive range 1 .. 6) of Unbounded_String :=
        [To_Unbounded_String ("capabilities"), To_Unbounded_String ("request"), To_Unbounded_String ("start"),
         To_Unbounded_String ("status"), To_Unbounded_String ("recover"), To_Unbounded_String ("cancel")];
   begin
      for Index in Expected'Range loop
         declare
            Value : constant Node := Doc.Element (Commands, Index);
         begin
            Require (Doc.Kind (Value) = String_Value);
            Require (Doc.As_String (Value) = To_String (Expected (Index)));
         end;
      end loop;
   end;
exception
   when Invalid_Contract | Constraint_Error =>
      Result := Make_Result (Incompatible_Contract, "unsupported assessment operation capabilities", "qm.quality.caps");
end Capabilities;
