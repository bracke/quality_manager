with Quality_Manager.Frames;

package body Quality_Manager.Storage.Inbox is
   use Ada.Strings.Unbounded;
   use Results;
   use Notifications;

   function Check (Value : Message) return Operation_Result is
     (Verify (Value.Notice, Value.Notice.Kind, To_String (Value.Owner), To_String (Value.Subject),
              To_String (Value.Occurrence), To_String (Value.Evidence)));

   function Encode (Value : Message) return Text is
      Data : Text;
   begin
      Frames.Put (Data, Value.Notice.Kind'Image);
      Frames.Put (Data, Value.Notice.Priority'Image);
      Frames.Put (Data, Value.Notice.Evidence_Id);
      Frames.Put (Data, To_String (Value.Owner));
      Frames.Put (Data, To_String (Value.Subject));
      Frames.Put (Data, To_String (Value.Occurrence));
      Frames.Put (Data, To_String (Value.Evidence));
      return Data;
   end Encode;

   procedure Enqueue (Item : in out Store; Value : Message; Result : out Operation_Result) is
      Data : Text;
   begin
      Result := Check (Value);
      if Result.Kind /= Success then return; end if;
      if not Actionable (Value.Notice.Kind) then
         Result := Make_Result (Invalid_Request, "routine successes require a periodic summary");
         return;
      end if;
      Data := Encode (Value);
      Inbox_Event (Item, Value.Notice.Id, True, Data, Result);
   end Enqueue;

   procedure Inspect (Item : in out Store; Id : String; Value : out Message; Result : out Operation_Result) is
      Data : Text;
      Found : Message;
      Cursor : Positive := 1;
   begin
      Value := (others => <>);
      Inbox_Event (Item, Id, False, Data, Result);
      if Result.Kind /= Success then return; end if;
      declare
         Bytes : constant String := To_String (Data);
         function Take return String is (Frames.Take (Bytes, Cursor));
      begin
         Found.Notice.Version := Schema_Version;
         Found.Notice.Id := Id;
         Found.Notice.Kind := Event_Kind'Value (Take);
         Found.Notice.Priority := Severity'Value (Take);
         Found.Notice.Evidence_Id := Take;
         Found.Owner := To_Unbounded_String (Take);
         Found.Subject := To_Unbounded_String (Take);
         Found.Occurrence := To_Unbounded_String (Take);
         Found.Evidence := To_Unbounded_String (Take);
         if not Actionable (Found.Notice.Kind) or else Encode (Found) /= Data then raise Frames.Invalid; end if;
         Result := Check (Found);
         if Result.Kind = Success then Value := Found; end if;
      exception
         when Frames.Invalid | Constraint_Error =>
            Result := Make_Result (Integrity_Error, "corrupt inbox observation");
      end;
   end Inspect;

   function Receipt (Item : Store; Value : Message) return Stored_Entity is
     (Internal_Id => 1, Kind => Event_Record, Terminal => True, Generation => 1,
      Entity_Key => To_Unbounded_String ("notice-seen:" & Value.Notice.Id),
      State => To_Unbounded_String ("SEEN_V1"),
      Payload => To_Unbounded_String (Identities.Canonical_Digest
        ([Identities.Text_Value ("notice-seen-v1"), Identities.Text_Value (Identity (Item)),
          Identities.Text_Value (Value.Notice.Id), Identities.Text_Value (Value.Notice.Evidence_Id)])));

   procedure Acknowledge
     (Item : in out Store; Id, Expected_Evidence : String; Result : out Operation_Result) is
      Value : Message;
   begin
      Inspect (Item, Id, Value, Result);
      if Result.Kind /= Success then return; end if;
      if Value.Notice.Evidence_Id /= Expected_Evidence then
         Result := Make_Result (Stale_Evidence, "notification evidence mismatch");
         return;
      end if;
      Put (Item, Receipt (Item, Value), Result);
   end Acknowledge;

   procedure Check_Receipt
     (Item : in out Store; Value : Message; Seen : out Boolean; Result : out Operation_Result) is
      Expected : Stored_Entity := Receipt (Item, Value);
      Row : Stored_Entity;
   begin
      Seen := False;
      Read (Item, To_String (Expected.Entity_Key), Row, Result);
      if Result.Kind = Not_Found then
         Result := Make_Result (Success);
      elsif Result.Kind = Success then
         Expected.Internal_Id := Row.Internal_Id;
         if Row = Expected then Seen := True;
         else Result := Make_Result (Integrity_Error, "invalid acknowledgement receipt");
         end if;
      end if;
   end Check_Receipt;

   procedure Acknowledged
     (Item : in out Store; Id : String; Seen : out Boolean; Result : out Operation_Result) is
      Value : Message;
   begin
      Seen := False;
      Inspect (Item, Id, Value, Result);
      if Result.Kind = Success then Check_Receipt (Item, Value, Seen, Result); end if;
   end Acknowledged;

   procedure Pending
     (Item : in out Store; Ids : out Identifiers.Vector; Maximum : Positive; Result : out Operation_Result) is
      Rows : Entity_Vectors.Vector;
      Found : Identifiers.Vector;
      Value : Message;
      Seen : Boolean;
   begin
      Ids.Clear;
      List (Item, Event_Record, Rows, 100_000, Result);
      if Result.Kind /= Success then return; end if;
      for Row of Rows loop
         if Index (Row.Entity_Key, "inbox:") = 1 then
            Inspect (Item, Slice (Row.Entity_Key, 7, Length (Row.Entity_Key)), Value, Result);
            if Result.Kind /= Success then return; end if;
            Check_Receipt (Item, Value, Seen, Result);
            if Result.Kind /= Success then return; end if;
            if not Seen then
               if Natural (Found.Length) = Maximum then
                  Result := Make_Result (Resource_Limit, "inbox scan limit exceeded");
                  return;
               end if;
               Found.Append (Value.Notice.Id);
            end if;
         end if;
      end loop;
      Ids := Found;
   end Pending;
end Quality_Manager.Storage.Inbox;
