with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Quality_Manager.Identities; use Quality_Manager.Identities;
with Quality_Manager.Frames;

package body Quality_Manager.Storage.Inbox.Delivery is
   use Results;
   use type Interfaces.Unsigned_64;
   function Number (Attempt : Ticket) return Natural is (Attempt.Ordinal);

   function Key (Attempt : Ticket) return String is
     ("notice-delivery:" & Canonical_Digest
        ([Text_Value ("delivery-v1"), Text_Value (Attempt.Id), Text_Value (Attempt.Via'Image),
          Number_Value (Interfaces.Unsigned_64 (Attempt.Ordinal))]));

   function Binding (Item : Store; Value : Message; Attempt : Ticket) return String is
     (Canonical_Digest ([Text_Value (Key (Attempt)), Text_Value (Identity (Item)),
                         Text_Value (Value.Notice.Evidence_Id), Text_Value (Attempt.Started'Image)]));

   function Event (Name, State, Payload : String) return Stored_Entity is
     (Internal_Id => 1, Kind => Event_Record, Entity_Key => To_Unbounded_String (Name),
      State => To_Unbounded_String (State), Payload => To_Unbounded_String (Payload),
      Terminal => True, Generation => 1);

   function Valid (Row : Stored_Entity; State : String) return Boolean is
     (Row.Kind = Event_Record and then Row.Terminal and then Row.Generation = 1 and then Row.State = State);

   function Payload (At_Time : Timestamp; Token : String) return String is
      Data : Text;
   begin
      Frames.Put (Data, At_Time'Image);
      Frames.Put (Data, Token);
      return To_String (Data);
   end Payload;

   procedure Decode (Row : Stored_Entity; At_Time : out Timestamp; Token : out Notifications.Digest) is
      Bytes : constant String := To_String (Row.Payload);
      Cursor : Positive := 1;
   begin
      At_Time := Timestamp'Value (Frames.Take (Bytes, Cursor));
      Token := Frames.Take (Bytes, Cursor);
      if Payload (At_Time, Token) /= Bytes or else (for some C of Token => C not in '0' .. '9' | 'a' .. 'f') then
         raise Frames.Invalid;
      end if;
   end Decode;

   function Outcome_Key (Attempt : Ticket; State : String; Completed : Timestamp; Receipt_Id : String)
                         return String is
     (Canonical_Digest ([Text_Value (Attempt.Binding), Text_Value (State),
                         Text_Value (Completed'Image), Text_Value (Receipt_Id)]));

   procedure Claim
     (Item : in out Store; Id : String; Via : Channel; Now : Timestamp;
      Attempt : out Ticket; Result : out Operation_Result) is
      Value : Message;
      Next : Ticket;
      Intent, Outcome : Stored_Entity;
      Completed : Timestamp;
      Token : Notifications.Digest;
      Due : Long_Long_Integer := 1;
   begin
      Attempt := (others => <>);
      Inspect (Item, Id, Value, Result);
      if Result.Kind /= Success then return; end if;
      Next.Id := Id;
      Next.Via := Via;
      for Index in 1 .. Maximum_Attempts loop
         Next.Ordinal := Index;
         Read (Item, Key (Next), Intent, Result);
         if Result.Kind = Not_Found then
            if Now < Due then
               Result := Make_Result (Not_Ready, "delivery retry deferred");
               return;
            end if;
            Next.Started := Now;
            Next.Binding := Binding (Item, Value, Next);
            Put (Item, Event (Key (Next), "DELIVERY_INTENT_V1", Payload (Now, Next.Binding)),
                 Result, Insert_Only => True);
            if Result.Kind = Success then Attempt := Next; end if;
            return;
         elsif Result.Kind /= Success then return;
         end if;
         Decode (Intent, Next.Started, Next.Binding);
         if not Valid (Intent, "DELIVERY_INTENT_V1") or else Next.Started < Due
           or else Next.Binding /= Binding (Item, Value, Next)
         then raise Frames.Invalid; end if;
         Read (Item, Key (Next) & ":result", Outcome, Result);
         if Result.Kind = Not_Found then
            Result := Make_Result (Not_Ready, "delivery outcome requires reconciliation");
            return;
         elsif Result.Kind /= Success then return;
         end if;
         declare
            Bytes : constant String := To_String (Outcome.Payload);
            Cursor : Positive := 1;
            Receipt_Id : constant Notifications.Digest := Frames.Take (Bytes, Cursor);
         begin
            Outcome.Payload := To_Unbounded_String (Bytes (Cursor .. Bytes'Last));
            Decode (Outcome, Completed, Token);
            if Token /= Outcome_Key (Next, To_String (Outcome.State), Completed, Receipt_Id) then
               raise Frames.Invalid;
            end if;
         end;
         if Completed < Next.Started then raise Frames.Invalid; end if;
         if Valid (Outcome, "DELIVERED_V1") then
            Result := Make_Result (Not_Ready, "already delivered");
            return;
         elsif not Valid (Outcome, "DELIVERY_FAILED_V1") then raise Frames.Invalid;
         end if;
         Due := Completed + (if Index = 1 then 60 else 300);
      end loop;
      Result := Make_Result (Resource_Limit, "delivery budget exhausted");
   exception
      when Frames.Invalid | Constraint_Error =>
         Result := Make_Result (Integrity_Error, "invalid delivery history");
   end Claim;

   procedure Finish
     (Item : in out Store; Attempt : Ticket; Delivered : Boolean; Now : Timestamp;
      Receipt : String; Result : out Operation_Result) is
      Intent : Stored_Entity;
      Value : Message;
   begin
      if Attempt.Ordinal = 0 or else Now < Attempt.Started or else Receipt'Length > 4_096
        or else not (for some C of Receipt => C > ' ')
      then
         Result := Make_Result (Invalid_Request, "invalid attempt, completion time or receipt");
         return;
      end if;
      Inspect (Item, Attempt.Id, Value, Result);
      if Result.Kind /= Success then return; end if;
      Read (Item, Key (Attempt), Intent, Result);
      if Result.Kind /= Success then return; end if;
      if Attempt.Binding /= Binding (Item, Value, Attempt) or else not Valid (Intent, "DELIVERY_INTENT_V1")
        or else Intent.Payload /= Payload (Attempt.Started, Attempt.Binding)
      then
         Result := Make_Result (Integrity_Error, "delivery intent mismatch");
         return;
      end if;
      declare
         State : constant String := (if Delivered then "DELIVERED_V1" else "DELIVERY_FAILED_V1");
         Receipt_Id : constant String := Canonical_Digest ([Text_Value ("delivery-receipt"), Text_Value (Receipt)]);
         Data : Text;
      begin
         Frames.Put (Data, Receipt_Id);
         Put (Item, Event (Key (Attempt) & ":result", State,
                           To_String (Data) & Payload (Now, Outcome_Key (Attempt, State, Now, Receipt_Id))), Result);
      end;
   end Finish;
end Quality_Manager.Storage.Inbox.Delivery;
