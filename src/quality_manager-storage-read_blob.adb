separate (Quality_Manager.Storage)
procedure Read_Blob
  (Item : in out Store; Tx : in out Database.Transactions.Transaction;
   Prefix, Reference, Domain : String; Value : out Unbounded_String; Result : out Operation_Result;
   Maximum : Positive := 16_384) is
   Status : Database.Status.Result;
   Chunk : Stored_Entity;
   Header : constant String := "journal-blob-v1:";
   Size_Start : constant Positive := Header'Length + 66;
   Invalid_Binding : exception;
   Count : Natural;

   function Nibble (Byte : Character) return Natural is
   begin
      if Byte in '0' .. '9' then return Character'Pos (Byte) - Character'Pos ('0');
      elsif Byte in 'a' .. 'f' then return Character'Pos (Byte) - Character'Pos ('a') + 10;
      else raise Invalid_Binding;
      end if;
   end Nibble;

   procedure Read_Header is
   begin
      if Reference'Length < Size_Start
        or else Reference (Reference'First .. Reference'First + Header'Length - 1) /= Header
        or else Reference (Reference'First + Size_Start - 2) /= ':'
      then raise Invalid_Binding; end if;
      declare
         Size : constant String := Reference (Reference'First + Size_Start - 1 .. Reference'Last);
      begin
         Count := Natural'Value (Size);
         if Count not in 1 .. Maximum or else Size /= Number_Image (Count) then raise Invalid_Binding; end if;
      end;
   end Read_Header;

   procedure Append_Chunk (Index : Positive) is
   begin
      Find_In_Transaction (Item, Tx, Prefix & ":" & Number_Image (Index), Chunk, Status);
      if not Database.Status.Is_Ok (Status) or else Chunk.Kind /= Metadata_Record
        or else To_String (Chunk.State) /= "JOURNAL_BLOB_V1" or else not Chunk.Terminal or else Chunk.Generation /= 1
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
   Read_Header;
   for Index in 1 .. (Count + 255) / 256 loop Append_Chunk (Index); end loop;
   if Blob_Reference (To_String (Value), Domain) /= Reference then raise Invalid_Binding; end if;
   Result := Make_Result (Success);
exception
   when Invalid_Binding | Constraint_Error =>
      Value := Null_Unbounded_String;
      Result := Make_Result (Integrity_Error, "missing or changed immutable binding", "qm.storage.blob");
end Read_Blob;
