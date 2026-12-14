with Ada.Command_Line;
with Ada.Text_IO;

--  Explicitly simulated owner transport. Real native capture is tested separately through its actual SDK tool.
procedure QM_Source_Inventories_Fixture is
   File : Ada.Text_IO.File_Type;
   Failed : Boolean := False;
begin
   if Ada.Command_Line.Argument_Count /= 6 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (2));
      return;
   end if;
   Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, "called.txt");
   Ada.Text_IO.Put_Line (File, "simulated inventory producer invoked");
   Ada.Text_IO.Close (File);
   Ada.Text_IO.Open (File, Ada.Text_IO.In_File, "mode.txt");
   Failed := Ada.Text_IO.Get_Line (File) = "negative";
   Ada.Text_IO.Close (File);
   Ada.Text_IO.Open (File, Ada.Text_IO.In_File, "reply.json");
   while not Ada.Text_IO.End_Of_File (File) loop Ada.Text_IO.Put_Line (Ada.Text_IO.Get_Line (File)); end loop;
   Ada.Text_IO.Close (File);
   if Failed then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (6)); end if;
end QM_Source_Inventories_Fixture;
