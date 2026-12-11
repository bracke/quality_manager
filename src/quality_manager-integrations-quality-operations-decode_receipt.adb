separate (Quality_Manager.Integrations.Quality.Operations)
procedure Decode_Receipt
  (Text, Command : String; Expected : Binding; Value : out Snapshot;
   Result : out Operation_Result) is
   Doc : Document;
   Bound : Binding;

   function Unsigned_Field (Key : String) return Interfaces.Unsigned_64 is
      Value : constant String := Operations.Text (Doc, Doc.Root, Key);
   begin
      Require (Value'Length in 1 .. 20);
      Require (for all Byte of Value => Byte in '0' .. '9');
      Require (Value'Length = 1 or else Value (Value'First) /= '0');
      return Interfaces.Unsigned_64'Value (Value);
   end Unsigned_Field;

   procedure Read_State is
      State : constant String := Operations.Text (Doc, Doc.Root, "state");
      Class : constant String := Operations.Text (Doc, Doc.Root, "classification");
      Terminal : constant Boolean := Doc.As_Boolean (Field (Doc, Doc.Root, "terminal", Boolean_Value));
   begin
      if State = "prepared" then Value.State := Prepared_State;
      elsif State = "running" then Value.State := Running_State;
      elsif State = "interrupted" then Value.State := Interrupted_State;
      elsif State = "recovering" then Value.State := Recovering_State;
      elsif State = "completed" then Value.State := Completed_State;
      elsif State = "failed" then Value.State := Failed_State;
      elsif State = "cancelled" then Value.State := Cancelled_State;
      else raise Invalid_Contract;
      end if;
      Require (Class = (if Value.State in Running_State | Recovering_State then "in_progress" else State));
      Require (Terminal = (Value.State in Completed_State | Failed_State | Cancelled_State));
   end Read_State;

   procedure Read_Ownership is
      Worker : constant String := Operations.Text (Doc, Doc.Root, "worker");
      Deadline : constant Interfaces.Unsigned_64 := Unsigned_Field ("lease_expires_at_ms");
   begin
      Value.Fence := Unsigned_Field ("fence");
      if Value.State = Prepared_State then Require (Value.Fence = 0);
      elsif Value.State /= Cancelled_State then Require (Value.Fence > 0);
      end if;
      if Value.State in Running_State | Recovering_State then
         Require (Token (Worker) and then Deadline > 0);
      else
         Require (Worker = "" and then Deadline = 0);
      end if;
   end Read_Ownership;
begin
   Value := (others => <>);
   Require (Length (Expected.Document) > 0 and then Command in "start" | "status" | "recover");
   Parse (Text, Doc);
   Require (Operations.Text (Doc, Doc.Root, "kind") = "assessment-operation");
   Require (Operations.Text (Doc, Doc.Root, "command") = Command);
   Require (Operations.Text (Doc, Doc.Root, "operation") = To_String (Expected.Fields (Operation_Field)));
   if not Doc.As_Boolean (Field (Doc, Doc.Root, "found", Boolean_Value)) then
      Require (Doc.Length (Doc.Root) = 7 and then Command = "status");
      Require (Operations.Text (Doc, Doc.Root, "classification") = "absent");
   else
      Require (Doc.Length (Doc.Root) = 15);
      Read_Body (Doc, Field (Doc, Doc.Root, "request", Object_Value), Bound);
      Require (Bound.Fields = Expected.Fields and then Bound.SHA256 = Expected.SHA256);
      Require (Operations.Text (Doc, Doc.Root, "request_sha256") = Digest (Expected));
      declare
         Run : constant Long_Long_Integer := Doc.As_Integer (Field (Doc, Doc.Root, "run_id", Integer_Value));
      begin
         Require (Run in 1 .. Long_Long_Integer (Natural'Last));
         Value.Run := Natural (Run);
      end;
      Read_State;
      Read_Ownership;
   end if;
   Result := Make_Result (Success);
exception
   when Invalid_Contract | Constraint_Error =>
      Value := (others => <>);
      Result := Make_Result (Incompatible_Contract, "invalid assessment operation receipt", "qm.quality.receipt");
end Decode_Receipt;
