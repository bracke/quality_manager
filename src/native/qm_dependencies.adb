with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Exceptions;
with Quality_Manager.CLI;
with Quality_Manager.Storage.Portfolio.Reports;

procedure QM_Dependencies is
   package Reports renames Quality_Manager.Storage.Portfolio.Reports;
   Args : Quality_Manager.CLI.Argument_Vectors.Vector;
begin
   if Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument (1) = "--help" then
      Ada.Text_IO.Put_Line (Reports.Usage);
      return;
   end if;
   for J in 1 .. Ada.Command_Line.Argument_Count loop
      Args.Append (Ada.Command_Line.Argument (J));
   end loop;
   Ada.Text_IO.Put_Line (Reports.Run (Args));
exception
   when E : Quality_Manager.Storage.Portfolio.Unavailable =>
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Message (E));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end QM_Dependencies;
