with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;
with Improve;
with Improve.Storage;
with Jsonlib.Documents;
with Jsonlib.Serializers;

--  Read-only supported Improve SDK identity adapter; no private persistence decoding or mutation.
procedure QM_Improve_State_Identity is
   Store : Improve.Storage.Store;
   Doc : Jsonlib.Documents.Document;
   Root : Jsonlib.Documents.Node;
begin
   if Ada.Command_Line.Argument_Count /= 1 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   Improve.Storage.Open (Store, Ada.Command_Line.Argument (1), Writable => False);
   declare
      Identity : constant String := Improve.Storage.Identity (Store);
   begin
      Improve.Storage.Close (Store);
      if Identity'Length = 0 then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         return;
      end if;
      Root := Doc.New_Object;
      Doc.Insert (Root, "schema_version", Doc.New_Integer (1));
      Doc.Insert (Root, "kind", Doc.New_String ("improve-state-identity"));
      Doc.Insert
        (Root, "state_schema_version", Doc.New_Integer (Long_Long_Integer (Improve.Storage.Current_Schema_Version)));
      Doc.Insert (Root, "identity", Doc.New_String (Identity));
      Doc.Set_Root (Root);
      Ada.Text_IO.Put_Line (Jsonlib.Serializers.To_String (Doc));
   end;
exception
   when E : Improve.Dependency_Error | Improve.Data_Error =>
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Message (E));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end QM_Improve_State_Identity;
