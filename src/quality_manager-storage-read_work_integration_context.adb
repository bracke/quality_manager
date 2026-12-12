separate (Quality_Manager.Storage)
procedure Read_Work_Integration_Context
  (Item : in out Store; Work_Id : String; Context : out Unbounded_String; Result : out Operation_Result) is
   Candidate : Quality_Manager.Candidates.Evidence;
   Row : Stored_Entity;
begin
   Context := Null_Unbounded_String;
   Read_Candidate (Item, Work_Id, Candidate, Result);
   if Result.Kind /= Success then return; end if;
   if Length (Candidate.Qualification_Digest) = 0 then
      Result := Make_Result (Not_Ready, "work has no complete qualification", "qm.integration.work-qualification");
      return;
   end if;
   Read (Item, "integration-work:" & Quality_Manager.Identities.Canonical_Digest
     ([Quality_Manager.Identities.Text_Value (Work_Id),
       Quality_Manager.Identities.Text_Value (To_String (Candidate.Qualification_Digest))]), Row, Result);
   if Result.Kind /= Success then return; end if;
   if Row.Kind /= Event_Record or else not Row.Terminal or else Row.Generation /= 1
     or else To_String (Row.State) /= "qualified-work-integration-v1" or else Length (Row.Payload) = 0
   then
      Result := Make_Result
        (Integrity_Error, "prepared work integration reference differs", "qm.integration.work-index");
      return;
   end if;
   Read_Integration_Context (Item, To_String (Row.Payload), Context, Result);
end Read_Work_Integration_Context;
