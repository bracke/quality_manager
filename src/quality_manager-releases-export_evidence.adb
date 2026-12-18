separate (Quality_Manager.Releases)
procedure Export_Evidence
  (Item        : in out Context;
   Release_Id  : String;
   Output_Path : String;
   Result      : out Operation_Result) is
   Bundle : Unbounded_String;
begin
   Read_Evidence (Item, Release_Id, null, Bundle, Result);
   if Result.Kind = Success then
      Write_File (Output_Path, To_String (Bundle), Result);
   end if;
end Export_Evidence;
