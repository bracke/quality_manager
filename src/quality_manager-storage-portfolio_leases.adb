separate (Quality_Manager.Storage)
procedure Portfolio_Leases
  (Item : in out Store; Action : Lease_Action; Graph : Positive; Owner : String;
   Expires : Interfaces.Unsigned_64; Keys : in out Fences.Map; Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Next : Positive := Item.Next_Id;
   Pending : Fences.Map := Keys;
   Status : Database.Status.Result;
   Row : Stored_Entity;
   Now : Interfaces.Unsigned_64;

   procedure Apply (Resource : String; Expected : Interfaces.Unsigned_64) is
      Key : constant String := "lease:" & Resource;
      New_Row : Boolean;
   begin
      Find_In_Transaction (Item, Tx, Key, Row, Status);
      New_Row := Status.Code = Database.Status.Not_Found;
      if New_Row then
         if Action /= Claim then return; end if;
         Row := (Next, Lease_Record, To_Unbounded_String (Key), To_Unbounded_String (Owner),
                 To_Unbounded_String (Expires'Image), False, 1);
         Next := Next + 1;
      elsif not Database.Status.Is_Ok (Status) then
         Result := Database_Failure (Status, "read portfolio lease");
         return;
      elsif Row.Kind /= Lease_Record or else Row.Terminal then
         Result := Make_Result (Integrity_Error, "invalid portfolio lease");
         return;
      elsif Action = Claim then
         if Interfaces.Unsigned_64'Value (To_String (Row.Payload)) > Now
           or else Row.Generation >= Interfaces.Unsigned_64 (Interfaces.Integer_64'Last)
         then return; end if;
         Row.Generation := Row.Generation + 1;
         Row.State := To_Unbounded_String (Owner);
         Row.Payload := To_Unbounded_String (Expires'Image);
      elsif Row.Generation /= Expected or else Row.State /= Owner then
         return;
      elsif Action = Verify then
         if Interfaces.Unsigned_64'Value (To_String (Row.Payload)) >= Expires then
            Result := Make_Result (Success);
         end if;
         return;
      else
         Row.Payload := To_Unbounded_String (" 0");
      end if;
      if New_Row then
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Row);
      else
         Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Row);
      end if;
      if not Database.Status.Is_Ok (Status) then
         Result := Database_Failure (Status, "write portfolio lease");
         return;
      end if;
      Pending.Replace (Resource, Row.Generation);
      Result := Make_Result (Success);
   end Apply;
begin
   Result := Make_Result (Invalid_Request, "invalid portfolio lease set");
   if Keys.Is_Empty or else Natural (Keys.Length) > 256 or else Owner'Length not in 1 .. 128
     or else Graph = Positive'Last
   then return; end if;
   if Action = Verify then Begin_Read (Item, Tx, Result); else Begin_Write (Item, Tx, Result); end if;
   if Result.Kind /= Success then return; end if;
   Now := Lease_Time;
   if Action /= Relinquish then
      Result := Make_Result (Stale_Evidence, "expired lease or superseded portfolio graph");
      Find_In_Transaction (Item, Tx, "portfolio-graph:" & Number_Image (Graph + 1), Row, Status);
      if Expires <= Now or else Status.Code /= Database.Status.Not_Found then
         Database.Transactions.Rollback (Tx);
         return;
      end if;
   end if;
   for Cursor in Keys.Iterate loop
      Result := Make_Result (Not_Ready, "portfolio lease unavailable or fenced");
      Apply (Fences.Key (Cursor), Fences.Element (Cursor));
      if Result.Kind /= Success then Database.Transactions.Rollback (Tx); return; end if;
   end loop;
   if Action = Verify then
      Database.Transactions.Rollback (Tx);
      return;
   end if;
   Status := Database.Transactions.Commit (Tx);
   if Database.Status.Is_Ok (Status) then
      Item.Next_Id := Next;
      Keys.Move (Pending);
   else
      Result := Database_Failure (Status, "commit portfolio leases");
   end if;
exception
   when Constraint_Error =>
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Integrity_Error, "invalid portfolio lease value");
end Portfolio_Leases;
