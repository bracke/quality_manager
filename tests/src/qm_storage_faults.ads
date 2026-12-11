--  Test-only corruption injection through the database owner's supported row API.
with Quality_Manager.Storage;

package QM_Storage_Faults is
   function Read (Path, Key : String; Column : Natural) return String;
   function Replace (Path, Key : String; Column : Natural; Value : String) return String;
   procedure Delete (Path, Key : String);
   procedure Inject_Chunk (Path, Key : String);
   procedure Restore (Path : String; Value : Quality_Manager.Storage.Stored_Entity);
end QM_Storage_Faults;
