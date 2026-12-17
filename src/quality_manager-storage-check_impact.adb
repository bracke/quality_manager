separate (Quality_Manager.Storage)
procedure Check_Impact
  (Item : in out Store; Tx : in out Database.Transactions.Transaction;
   Project : Identities.Project_Key; Evidence : Qualification.Witness; Result : out Operation_Result;
   Document : access Unbounded_String := null) is
   Key : constant String := Impact_Key (Project, Evidence);
   Status : Database.Status.Result;
   Row, Graph : Stored_Entity;
   Bytes : Unbounded_String;

   function Held (Report : String) return Boolean is
      Start : Positive := Report'First;
   begin
      if Frames.Take (Report, Start) /= "portfolio-impact-v2" then return False; end if;
      declare
         Binding : constant String := Frames.Take (Report, Start);
         Pos : Positive := Binding'First;
         Version : constant String := Frames.Take (Binding, Pos);
         Owner : constant String := Frames.Take (Binding, Pos);
         Count : constant Positive := Positive'Value (Frames.Take (Binding, Pos));
         Lease : Stored_Entity;
         Now : constant Interfaces.Unsigned_64 := Lease_Time;
      begin
         if Version /= "portfolio-fences-v1" or else Count > 256 then return False; end if;
         for Index in 1 .. Count loop
            declare
               Resource : constant String := Frames.Take (Binding, Pos);
               Token : constant String := Frames.Take (Binding, Pos);
               Fence : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Value (Token);
            begin
               Find_In_Transaction (Item, Tx, "lease:" & Resource, Lease, Status);
               if not Database.Status.Is_Ok (Status) or else Lease.Kind /= Lease_Record or else Lease.Terminal
                 or else Lease.State /= Owner or else Lease.Generation /= Fence
                 or else Interfaces.Unsigned_64'Value (To_String (Lease.Payload)) <= Now
               then return False; end if;
            end;
         end loop;
         return Pos > Binding'Last;
      end;
   exception
      when Frames.Invalid | Constraint_Error => return False;
   end Held;
begin
   --  Legacy stores without a portfolio retain the original independent Impact contract.
   Find_In_Transaction (Item, Tx, "portfolio-graph:1", Graph, Status);
   if Status.Code = Database.Status.Not_Found and then Document = null
     and then Ada.Strings.Fixed.Index (To_String (Evidence.Evidence_Id), "portfolio-impact:") /= 1
   then
      Result := Make_Result (Success);
      return;
   end if;
   Result := Make_Result (Not_Ready, "missing mandatory consumer evidence", "qm.impact.missing");
   if not Database.Status.Is_Ok (Status) then return; end if;
   Find_In_Transaction (Item, Tx, Key, Row, Status);
   if not Database.Status.Is_Ok (Status) or else Row.Kind /= Metadata_Record or else not Row.Terminal
     or else Row.State /= "PORTFOLIO_IMPACT_V1"
     or else Row.Generation not in 1 .. Interfaces.Unsigned_64 (Positive'Last - 1)
   then return; end if;
   declare
      Generation : constant Positive := Positive (Row.Generation);
      Head : constant String := "portfolio-graph:" & Number_Image (Generation);
   begin
      Result := Make_Result (Stale_Evidence, "consumer graph is no longer current", "qm.impact.graph");
      Find_In_Transaction (Item, Tx, "portfolio-graph:" & Number_Image (Generation + 1), Graph, Status);
      if Status.Code /= Database.Status.Not_Found then return; end if;
      Find_In_Transaction (Item, Tx, Head, Graph, Status);
      if not Database.Status.Is_Ok (Status) or else Graph.Kind /= Metadata_Record or else not Graph.Terminal
        or else Graph.State /= "PORTFOLIO_GRAPH_V1" or else Graph.Generation /= Row.Generation
      then return; end if;
      Read_Blob (Item, Tx, Head, To_String (Graph.Payload), Head & ":" & Identity (Item), Bytes, Result, 1_048_576);
      if Result.Kind /= Success then return; end if;
      Read_Blob (Item, Tx, Key, To_String (Row.Payload), Key & ":" & To_String (Graph.Payload), Bytes, Result, 524_288);
      if Result.Kind /= Success then return; end if;
      if Evidence.Evidence_Digest /= GNAT.SHA256.Digest (To_String (Bytes)) then
         Result := Make_Result (Integrity_Error, "corrupt consumer report", "qm.impact.corrupt");
      elsif not Held (To_String (Bytes)) then
         Result := Make_Result (Stale_Evidence, "consumer reservation lost", "qm.impact.fenced");
      elsif Document /= null then
         Document.all := Bytes;
      end if;
   end;
end Check_Impact;
