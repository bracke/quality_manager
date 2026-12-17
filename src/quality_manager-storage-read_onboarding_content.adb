with GNAT.SHA256;

separate (Quality_Manager.Storage)
procedure Read_Onboarding_Content
  (Item : in out Store; Reference : String; Payload : out Unbounded_String; Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Row : Stored_Entity;
   Status : Database.Status.Result;
begin
   Payload := Null_Unbounded_String;
   if Reference'Length /= 64 or else (for some Char of Reference => Char not in '0' .. '9' | 'a' .. 'f') then
      Result := Make_Result (Integrity_Error, "invalid onboarding content reference");
      return;
   end if;
   Begin_Read (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, "onboarding-content:" & Reference, Row, Status);
   if not Database.Status.Is_Ok (Status) then
      Result := Database_Failure (Status, "read immutable onboarding content");
   elsif Row.Kind /= Metadata_Record or else To_String (Row.State) /= "ONBOARDING_CONTENT_V1"
     or else not Row.Terminal or else Row.Generation /= 1
   then
      Result := Make_Result (Integrity_Error, "invalid onboarding content record");
   else
      Read_Blob (Item, Tx, "onboarding-content:" & Reference & ":payload", To_String (Row.Payload),
                 "project-onboarding-v1", Payload, Result, Maximum => 1_048_576);
      if Result.Kind = Success and then GNAT.SHA256.Digest (To_String (Payload)) /= Reference then
         Payload := Null_Unbounded_String;
         Result := Make_Result (Integrity_Error, "onboarding content hash mismatch");
      end if;
   end if;
   if Result.Kind /= Success then Payload := Null_Unbounded_String; end if;
   Database.Transactions.Rollback (Tx);
end Read_Onboarding_Content;
