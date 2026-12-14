separate (Quality_Manager.Storage)
procedure Read_Retired_Candidate
  (Item : in out Store; Work_Key, Subject : String;
   Value : out Quality_Manager.Candidates.Evidence;
   Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Work, Retired, Event : Stored_Entity;
   Status : Database.Status.Result;
   Decoded : Quality_Manager.Candidates.Evidence;
   Payload, Audit : Unbounded_String;

   function Valid_Identity return Boolean is
     (Work_Key'Length in 1 .. 1_024 and then Subject'Length = 64
      and then (for all Letter of Subject => Letter in '0' .. '9' | 'a' .. 'f'));

   function Headers_Valid return Boolean is
     (Work.Kind = Work_Item_Record and then Retired.Kind = Candidate_Record and then Retired.Terminal
      and then To_String (Retired.State) = "BLOCKED" and then Retired.Generation > 0);

   function Matches_Subject return Boolean is
     (To_String (Decoded.Work_Id) = Work_Key
      and then To_String (Decoded.Work_Digest) = Quality_Manager.Candidates.Work_Digest (To_String (Work.Payload))
      and then Quality_Manager.Candidates.Subject_Digest (Decoded) = Subject);

   procedure Refuse (Detail, Code : String) is
   begin
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Integrity_Error, Detail, Code);
   end Refuse;

   function Found (Key : String; Row : out Stored_Entity) return Boolean is
   begin
      Find_In_Transaction (Item, Tx, Key, Row, Status);
      if Database.Status.Is_Ok (Status) then return True; end if;
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "read exact retired candidate history");
      return False;
   end Found;
begin
   Value := (others => <>);
   if not Valid_Identity
   then
      Result := Make_Result (Invalid_Request, "retired candidate identity is incomplete", "qm.candidate.history-id");
      return;
   end if;
   Begin_Read (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   if not Found (Work_Key, Work)
     or else not Found ("retired-candidate:" & Work_Key & ":" & Subject, Retired)
   then
      return;
   elsif not Headers_Valid
   then
      Refuse ("retired candidate headers disagree", "qm.candidate.history-header");
      return;
   end if;
   declare
      Pointer : constant String := To_String (Retired.Payload);
      Cut : constant Natural := Ada.Strings.Fixed.Index (Pointer, String'(1 => ASCII.LF));
   begin
      if Cut = 0 then
         Refuse ("retired candidate evidence pointer is missing", "qm.candidate.history-pointer");
         return;
      end if;
      Read_Blob (Item, Tx, Pointer (Pointer'First .. Cut - 1) & ":evidence", Pointer (Cut + 1 .. Pointer'Last),
                 "candidate-evidence-v1", Payload, Result);
      if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
      if not Found (Pointer (Pointer'First .. Cut - 1), Event) then return; end if;
      if Event.Kind /= Event_Record or else not Event.Terminal then
         Refuse ("retired candidate event is missing", "qm.candidate.history-event");
         return;
      end if;
      Read_Blob (Item, Tx, Pointer (Pointer'First .. Cut - 1) & ":audit", To_String (Event.Payload),
                 "candidate-audit-v1", Audit, Result);
   end;
   if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
   Quality_Manager.Candidates.Decode (To_String (Payload), Decoded, Result);
   if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
   if not Matches_Subject
   then
      Refuse ("retired candidate belongs to different work or execution", "qm.candidate.history-binding");
      return;
   end if;
   Result := Quality_Manager.Candidates.Validate (Decoded, Quality_Manager.Model.Blocked);
   Database.Transactions.Rollback (Tx);
   if Result.Kind = Success then Value := Decoded; end if;
end Read_Retired_Candidate;
