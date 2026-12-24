separate (Quality_Manager.Storage)
procedure Open
  (Item : in out Store; Path : String; Writable : Boolean;
   Result : out Operation_Result; Upgrade_Schema : Boolean := False; Require_Existing : Boolean := False;
   Wait_For_Reader : Boolean := False) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
begin
   Open_Store (Item, Path, Writable, Result, Upgrade_Schema, Require_Existing,
               Lock_Wait => (if Wait_For_Reader then 15.0 else 0.0));
end Open;
