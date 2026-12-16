separate (Quality_Manager.Storage)
procedure Open
  (Item : in out Store; Path : String; Writable : Boolean;
   Result : out Operation_Result; Upgrade_Schema : Boolean := False; Require_Existing : Boolean := False) is
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
begin
   Open_Store (Item, Path, Writable, Result, Upgrade_Schema, Require_Existing);
end Open;
