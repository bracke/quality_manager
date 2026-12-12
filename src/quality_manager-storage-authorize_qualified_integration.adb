with Quality_Manager.Integration_Contracts;
with Quality_Manager.Integration_Contexts;

separate (Quality_Manager.Storage)
procedure Authorize_Qualified_Integration
  (Item : in out Store; Request : String; Now : Interfaces.Unsigned_64;
   Reply : out Unbounded_String; Result : out Operation_Result) is
   package C renames Quality_Manager.Integration_Contracts;
   package Contexts renames Quality_Manager.Integration_Contexts;
   Bound : C.Binding;
   Context : Contexts.Context;
   Payload : Unbounded_String;
   use type C.Binding;

begin
   Reply := Null_Unbounded_String;
   C.Decode_Request (Request, Bound, Result);
   if Result.Kind /= Success then return; end if;
   Read_Integration_Context (Item, To_String (Bound (C.Integration_Operation)), Payload, Result);
   if Result.Kind /= Success then return; end if;
   Contexts.Decode (To_String (Payload), Context, Result);
   if Result.Kind /= Success then return; end if;
   if Context.Native /= Bound then
      Result := Make_Result
        (Stale_Evidence, "native request substitutes prepared evidence", "qm.integration.substitution");
      return;
   end if;
   Process_Qualified_Integration (Item, To_String (Payload), Now, True, Reply, Result);
end Authorize_Qualified_Integration;
