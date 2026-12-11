with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Strings.Wide_Wide_Unbounded;
with Ada.Strings.Unbounded;
with AUnit.Assertions; use AUnit.Assertions;
with Database;
with Database.Catalog;
with Database.Predicates;
with Database.Rows;
with Database.Schema;
with Database.Status;
with Database.Tables;
with Database.Transactions;
with Database.Values;

package body QM_Storage_Faults is
   function Decode (Value : String) return Wide_Wide_String is
     (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Value));
   function Encode (Value : Wide_Wide_String) return String is
     (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Value));
   function Identity (Value : Database.Rows.Row) return Database.Rows.Row is (Value);
   function Key_Of (Value : Database.Rows.Row) return Positive is (Database.Rows.Get (Value, 0).Int);
   function Key_Value (Value : Positive) return Database.Values.Value is (Database.Values.From_Integer (Value));
   package Tables is new Database.Tables.Typed
     (Database.Rows.Row, Positive, Identity, Identity, Key_Of, Key_Value);

   function Change
     (Path, Key : String; Column : Natural; Value : String; Write, Remove, Insert : Boolean;
      Entity : access constant Quality_Manager.Storage.Stored_Entity := null) return String is
      DB : Database.Handle;
      Tx : Database.Transactions.Transaction;
      Schema : Database.Schema.Table_Schema;
      Status : Database.Status.Result;
      Cursor : Tables.Cursor;
      Row : Database.Rows.Row;
      Previous : Ada.Strings.Unbounded.Unbounded_String;
   begin
      Database.Open (DB, Decode (Path));
      Assert (Database.Last_Operation_Succeeded (DB), "raw fault fixture opens its private database");
      Status := Database.Catalog.Find_By_Name (Database.Catalog_State_Key (DB), "quality_manager_records", Schema);
      Assert (Database.Status.Is_Ok (Status), "raw fault fixture resolves the declared coordinator table");
      Database.Transactions.Begin_Write (DB, Tx);
      if Insert then
         Database.Rows.Append (Row, Database.Values.From_Integer (999_999));
         Database.Rows.Append (Row, Database.Values.From_Text ("Metadata_Record"));
         Database.Rows.Append (Row, Database.Values.From_Text (Decode (Key)));
         Database.Rows.Append (Row, Database.Values.From_Text ("JOURNAL_BLOB_V1"));
         Database.Rows.Append (Row, Database.Values.From_Text ("aa"));
         Database.Rows.Append (Row, Database.Values.From_Boolean (True));
         Database.Rows.Append (Row, Database.Values.From_Long_Integer (1));
         Status := Tables.Insert (Tx, DB, Schema, Row);
      else
         Status := Tables.Scan
           (Tx, DB, Schema, Database.Predicates.Column_Equals (2, Database.Values.From_Text (Decode (Key))), Cursor);
         Assert (Database.Status.Is_Ok (Status) and then Tables.Has_Element (Cursor),
                 "fault target row exists: " & Key);
         Row := Tables.Element (Cursor);
         Previous := Ada.Strings.Unbounded.To_Unbounded_String
           (Encode (Ada.Strings.Wide_Wide_Unbounded.To_Wide_Wide_String (Database.Rows.Get (Row, Column).Text)));
         if Remove then Status := Tables.Delete (Tx, DB, Schema, Key_Of (Row));
         elsif Write then
            if Entity = null then
               Database.Rows.Replace (Row, Column, Database.Values.From_Text (Decode (Value)));
            else
               Database.Rows.Replace (Row, 3, Database.Values.From_Text
                 (Decode (Ada.Strings.Unbounded.To_String (Entity.State))));
               Database.Rows.Replace (Row, 4, Database.Values.From_Text
                 (Decode (Ada.Strings.Unbounded.To_String (Entity.Payload))));
               Database.Rows.Replace (Row, 5, Database.Values.From_Boolean (Entity.Terminal));
               Database.Rows.Replace
                 (Row, 6, Database.Values.From_Long_Integer (Long_Long_Integer (Entity.Generation)));
            end if;
            Status := Tables.Update (Tx, DB, Schema, Row);
         end if;
      end if;
      Assert (Database.Status.Is_Ok (Status), "fault row mutation succeeds");
      if Write or else Remove or else Insert then Status := Database.Transactions.Commit (Tx);
      else Database.Transactions.Rollback (Tx);
      end if;
      Assert (Database.Status.Is_Ok (Status), "fault transaction commits");
      Database.Close (DB);
      return Ada.Strings.Unbounded.To_String (Previous);
   end Change;

   function Read (Path, Key : String; Column : Natural) return String is
     (Change (Path, Key, Column, "", False, False, False));
   function Replace (Path, Key : String; Column : Natural; Value : String) return String is
     (Change (Path, Key, Column, Value, True, False, False));
   procedure Delete (Path, Key : String) is
      Ignored : constant String := Change (Path, Key, 4, "", False, True, False);
      pragma Unreferenced (Ignored);
   begin null; end Delete;
   procedure Inject_Chunk (Path, Key : String) is
      Ignored : constant String := Change (Path, Key, 4, "", False, False, True);
      pragma Unreferenced (Ignored);
   begin null; end Inject_Chunk;
   procedure Restore (Path : String; Value : Quality_Manager.Storage.Stored_Entity) is
      Entity : aliased constant Quality_Manager.Storage.Stored_Entity := Value;
      Ignored : constant String := Change
        (Path, Ada.Strings.Unbounded.To_String (Value.Entity_Key), 4, "", True, False, False, Entity'Access);
      pragma Unreferenced (Ignored);
   begin null; end Restore;
end QM_Storage_Faults;
