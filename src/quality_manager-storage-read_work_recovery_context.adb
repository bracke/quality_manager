separate (Quality_Manager.Storage)
procedure Read_Work_Recovery_Context
  (Item : in out Store; Work_Id : String; Context : out Unbounded_String; Result : out Operation_Result) is
   Candidate : Quality_Manager.Candidates.Evidence;
   Row : Stored_Entity;
   use Quality_Manager.Identities;
begin
   Context := Null_Unbounded_String;
   Read_Candidate (Item, Work_Id, Candidate, Result);
   if Result.Kind /= Success then return; end if;
   if Length (Candidate.Integration_Operation) = 0 or else Length (Candidate.Final_Verification) = 0 then
      Result := Make_Result
        (Not_Ready, "work has no exact failed post-integration verification", "qm.recovery.work-failure");
      return;
   end if;
   Read (Item, "recovery-work:" & Canonical_Digest
     ([Text_Value (Work_Id), Text_Value (To_String (Candidate.Integration_Operation)),
       Text_Value (To_String (Candidate.Final_Verification))]), Row, Result);
   if Result.Kind /= Success then return; end if;
   if Row.Kind /= Event_Record or else not Row.Terminal or else Row.Generation /= 1
     or else To_String (Row.State) /= "qualified-work-recovery-v1" or else Length (Row.Payload) = 0
   then
      Result := Make_Result (Integrity_Error, "prepared work recovery reference differs", "qm.recovery.work-index");
      return;
   end if;
   Read_Recovery_Context (Item, To_String (Row.Payload), Context, Result);
end Read_Work_Recovery_Context;
