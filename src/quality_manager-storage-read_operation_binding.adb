separate (Quality_Manager.Storage)
procedure Read_Operation_Binding
  (Item : in out Store; Operation : Quality_Manager.Identities.Operation_Id;
   Kind : Operation_Binding_Kind; Value : out Unbounded_String; Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Status : Database.Status.Result;
   Journal, Chunk : Stored_Entity;
   Reference : Unbounded_String;
   Prefix : constant String := Binding_Name (Kind) & "=";
   Header : constant String := "journal-blob-v1:";
   Invalid_Binding : exception;
   Count : Natural;

   function Nibble (Byte : Character) return Natural is
   begin
      if Byte in '0' .. '9' then return Character'Pos (Byte) - Character'Pos ('0');
      elsif Byte in 'a' .. 'f' then return Character'Pos (Byte) - Character'Pos ('a') + 10;
      else raise Invalid_Binding;
      end if;
   end Nibble;

   procedure Find_Reference is
      Payload : constant String := To_String (Journal.Payload);
      First : Positive := Payload'First;
      Found : Boolean := False;
   begin
      while First <= Payload'Last loop
         declare
            Last : Natural := Ada.Strings.Fixed.Index (Payload, String'(1 => ASCII.LF), From => First);
         begin
            if Last = 0 then Last := Payload'Last + 1; end if;
            if Last - First >= Prefix'Length
              and then Payload (First .. First + Prefix'Length - 1) = Prefix
            then
               if Found then raise Invalid_Binding; end if;
               Found := True;
               Reference := To_Unbounded_String (Payload (First + Prefix'Length .. Last - 1));
            end if;
            First := Last + 1;
         end;
      end loop;
      declare
         Text : constant String := To_String (Reference);
         Size_Start : constant Positive := Header'Length + 66;
      begin
         if Text'Length < Size_Start or else Text (1 .. Header'Length) /= Header
           or else Text (Size_Start - 1) /= ':'
         then raise Invalid_Binding; end if;
         Count := Natural'Value (Text (Size_Start .. Text'Last));
         if Count not in 1 .. 16_384 or else
           Text (Size_Start .. Text'Last) /= Number_Image (Count)
         then raise Invalid_Binding; end if;
      end;
   end Find_Reference;

   procedure Append_Chunk (Index : Positive) is
   begin
      Find_In_Transaction
        (Item, Tx, Operation_Key (Operation) & ":" & Binding_Name (Kind) & ":" & Number_Image (Index), Chunk, Status);
      if not Database.Status.Is_Ok (Status) then raise Invalid_Binding; end if;
      if Chunk.Kind /= Metadata_Record or else To_String (Chunk.State) /= "JOURNAL_BLOB_V1"
        or else not Chunk.Terminal or else Chunk.Generation /= 1
      then raise Invalid_Binding; end if;
      declare
         Bytes : constant String := To_String (Chunk.Payload);
         Expected : constant Natural := Natural'Min (256, Count - (Index - 1) * 256);
      begin
         if Bytes'Length /= 2 * Expected then raise Invalid_Binding; end if;
         for Position in 0 .. Expected - 1 loop
            Append (Value, Character'Val (16 * Nibble (Bytes (2 * Position + 1)) + Nibble (Bytes (2 * Position + 2))));
         end loop;
      end;
   end Append_Chunk;
begin
   Value := Null_Unbounded_String;
   Begin_Read (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, Operation_Key (Operation), Journal, Status);
   if not Database.Status.Is_Ok (Status) then
      Database.Transactions.Rollback (Tx);
      Result := Database_Failure (Status, "load operation binding");
      return;
   end if;
   if Journal.Kind /= Journal_Record then raise Invalid_Binding; end if;
   Find_Reference;
   for Index in 1 .. (Count + 255) / 256 loop Append_Chunk (Index); end loop;
   if Binding_Reference (To_String (Value), Kind) /= To_String (Reference) then raise Invalid_Binding; end if;
   Database.Transactions.Rollback (Tx);
   Result := Make_Result (Success);
exception
   when Invalid_Binding | Constraint_Error =>
      Database.Transactions.Rollback (Tx);
      Value := Null_Unbounded_String;
      Result := Make_Result (Integrity_Error, "missing or changed immutable operation binding", "qm.journal.binding");
end Read_Operation_Binding;
