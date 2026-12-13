with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Directories;
with Ada.Streams.Stream_IO;
with Hostkit.FS;
with Interfaces;
with Quality_Manager.Integration_Contracts;
with Quality_Manager.Recovery_Contracts;
with Quality_Manager.Storage;

package body Quality_Manager.Integration_Authority is
   use Ada.Strings.Unbounded;
   use Quality_Manager.Results;
   use type Ada.Directories.File_Kind;

   function Safe_File (Path : String) return Boolean is
   begin
      if Path'Length not in 1 .. 4_096 or else Path (Path'First) /= '/'
        or else Ada.Directories.Full_Name (Path) /= Path
        or else not Ada.Directories.Exists (Path) or else Ada.Directories.Kind (Path) /= Ada.Directories.Ordinary_File
      then return False; end if;
      for Index in Path'Range loop
         if (Index = Path'Last or else Path (Index + 1) = '/')
           and then Hostkit.FS.Is_Link (Path (Path'First .. Index))
         then return False; end if;
      end loop;
      return True;
   end Safe_File;

   procedure Read_Request (Path : String; Maximum : Positive; Payload : out Unbounded_String) is
      package IO renames Ada.Streams.Stream_IO;
      File : IO.File_Type;
      Data : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (Maximum + 1));
      Last : Ada.Streams.Stream_Element_Offset;
      use type Ada.Streams.Stream_Element_Offset;
   begin
      Payload := Null_Unbounded_String;
      IO.Open (File, IO.In_File, Path);
      if IO.Size (File) not in 1 .. IO.Count (Maximum) then IO.Close (File); raise Constraint_Error; end if;
      IO.Read (File, Data, Last);
      if Last not in 1 .. Ada.Streams.Stream_Element_Offset (Maximum) or else not IO.End_Of_File (File) then
         IO.Close (File);
         raise Constraint_Error;
      end if;
      IO.Close (File);
      for Index in 1 .. Last loop Append (Payload, Character'Val (Data (Index))); end loop;
   exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error | IO.Device_Error | IO.End_Error =>
         if IO.Is_Open (File) then IO.Close (File); end if;
         raise;
   end Read_Request;

   procedure Serve
     (Database_Path, Request_Path : String; Recovery : Boolean;
      Reply : out Unbounded_String; Result : out Operation_Result) is
      Store : Quality_Manager.Storage.Store;
      Payload : Unbounded_String;
      Closed : Operation_Result;
   begin
      Reply := Null_Unbounded_String;
      if not Safe_File (Database_Path) or else not Safe_File (Request_Path) then
         Result := Make_Result
           (Invalid_Request, "authority requires existing safe absolute files", "qm.authority.paths");
         return;
      end if;
      Read_Request
        (Request_Path,
         (if Recovery then Quality_Manager.Recovery_Contracts.Maximum_Request_Bytes else 98_304), Payload);
      if Recovery then
         declare
            Bound : Quality_Manager.Recovery_Contracts.Binding;
         begin
            Quality_Manager.Recovery_Contracts.Decode_Request (To_String (Payload), Bound, Result);
         end;
      else
         declare
            Bound : Quality_Manager.Integration_Contracts.Binding;
         begin
            Quality_Manager.Integration_Contracts.Decode_Request (To_String (Payload), Bound, Result);
         end;
      end if;
      if Result.Kind /= Success then return; end if;
      Quality_Manager.Storage.Open (Store, Database_Path, True, Result);
      if Result.Kind /= Success then return; end if;
      if Recovery then
         Quality_Manager.Storage.Authorize_Qualified_Recovery
           (Store, To_String (Payload), Interfaces.Unsigned_64
              (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)), Reply, Result);
      else
         Quality_Manager.Storage.Authorize_Qualified_Integration
           (Store, To_String (Payload), Interfaces.Unsigned_64
              (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)), Reply, Result);
      end if;
      Quality_Manager.Storage.Close (Store, Closed);
      if Result.Kind = Success and then Closed.Kind /= Success then Result := Closed; end if;
      if Result.Kind /= Success then Reply := Null_Unbounded_String; end if;
   exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error | Ada.Streams.Stream_IO.Device_Error
         | Ada.Streams.Stream_IO.End_Error | Constraint_Error =>
         Reply := Null_Unbounded_String;
         Result := Make_Result (Integrity_Error, "independent authority input is unavailable", "qm.authority.input");
   end Serve;

   procedure Run
     (Database_Path, Request_Path : String; Reply : out Unbounded_String; Result : out Operation_Result) is
   begin
      Serve (Database_Path, Request_Path, False, Reply, Result);
   end Run;

   procedure Run_Recovery
     (Database_Path, Request_Path : String; Reply : out Unbounded_String; Result : out Operation_Result) is
   begin
      Serve (Database_Path, Request_Path, True, Reply, Result);
   end Run_Recovery;
end Quality_Manager.Integration_Authority;
