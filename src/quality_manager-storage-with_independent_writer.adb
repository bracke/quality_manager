separate (Quality_Manager.Storage)
procedure With_Independent_Writer
  (Item : in out Store; Work : not null access procedure; Result : out Operation_Result) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Path : constant String := To_String (Item.Store_Path);
   Installation : constant String := To_String (Item.Store_Id);

   procedure Reopen is
   begin
      if not Ada.Directories.Exists (Path) then
         Result := Make_Result (Integrity_Error, "authority database disappeared", "qm.storage.authority-missing");
         return;
      end if;
      Open_Store (Item, Path, True, Result, Require_Existing => True, Lock_Wait => 180.0);
      if Result.Kind = Success and then To_String (Item.Store_Id) /= Installation then
         Close_Store (Item, Result);
         Result := Make_Result (Integrity_Error, "authority installation changed", "qm.storage.authority-identity");
      end if;
   end Reopen;
begin
   if not Is_Open (Item) or else not Item.Writable or else Path = "" then
      Result := Make_Result (Authorization_Required, "independent writer requires an open writable store",
                             "qm.storage.authority-store");
      return;
   end if;
   Close_Store (Item, Result);
   if Result.Kind /= Success then return; end if;
   begin
      Work.all;
   exception
      when others =>  --  AQ: audited exception boundary; restore the handle before propagating callback failure.
         Reopen;
         raise;
   end;
   Reopen;
end With_Independent_Writer;
