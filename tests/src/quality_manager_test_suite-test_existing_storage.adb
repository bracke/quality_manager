separate (Quality_Manager_Test_Suite)
procedure Test_Existing_Storage (Item : in out Fixture) is
   pragma Unreferenced (Item);
   Root : constant String := "/tmp/qm-phase12-existing-storage";
   Store : Quality_Manager.Storage.Store;
   Result : Quality_Manager.Results.Operation_Result;
   Identity : Unbounded_String;
begin
   if Ada.Directories.Exists (Root) then Ada.Directories.Delete_Tree (Root); end if;
   Quality_Manager.Storage.Open
     (Store, Root & "/missing/coordinator.db", True, Result, Require_Existing => True);
   Assert (Result.Kind = Quality_Manager.Results.Not_Found and then not Quality_Manager.Storage.Is_Open (Store),
           "existing-only writable open must refuse a missing coordinator carrier");
   Assert (not Ada.Directories.Exists (Root), "refusal must not create even the database parent directory");
   Ada.Directories.Create_Directory (Root);
   Quality_Manager.Storage.Open (Store, Root & "/coordinator.db", True, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "legacy explicit initialization still creates the store");
   Identity := To_Unbounded_String (Quality_Manager.Storage.Identity (Store));
   Quality_Manager.Storage.Close (Store, Result);
   Quality_Manager.Storage.Open (Store, Root & "/coordinator.db", True, Result, Require_Existing => True);
   Assert (Result.Kind = Quality_Manager.Results.Success
           and then Quality_Manager.Storage.Identity (Store) = To_String (Identity),
           "existing-only writable open preserves the accepted installation identity");
   Quality_Manager.Storage.Close (Store, Result);
   Ada.Directories.Delete_Tree (Root);
exception
   when others =>  --  AQ: audited exception boundary
      Quality_Manager.Storage.Close (Store, Result);
      raise;
end Test_Existing_Storage;
