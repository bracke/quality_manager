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

   procedure Pending
     (Item : in out Store; Ids : out Identifiers.Vector; Maximum : Positive; Result : out Operation_Result) is
      Rows : Entity_Vectors.Vector;
      Found : Identifiers.Vector;
      Value : Message;
   begin
      Ids.Clear;
      List (Item, Event_Record, Rows, 100_000, Result);
      if Result.Kind /= Success then return; end if;
      for Row of Rows loop
         if Index (Row.Entity_Key, "inbox:") = 1 then
            if Natural (Found.Length) = Maximum then
               Result := Make_Result (Resource_Limit, "inbox scan limit exceeded");
               return;
            end if;
            Inspect (Item, Slice (Row.Entity_Key, 7, Length (Row.Entity_Key)), Value, Result);
            if Result.Kind /= Success then return; end if;
            Found.Append (Value.Notice.Id);
         end if;
      end loop;
      Ids := Found;
   end Pending;
end Quality_Manager.Storage.Inbox;
