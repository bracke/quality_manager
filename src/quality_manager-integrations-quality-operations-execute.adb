separate (Quality_Manager.Integrations.Quality.Operations)
procedure Execute
  (Item : Adapter; Expected : Binding; Worker, Profile : String; Recover : Boolean;
   Value : out Snapshot; Result : out Operation_Result) is
   Directory : Unbounded_String;
   package IO renames Ada.Streams.Stream_IO;
   File : IO.File_Type;
   Args : Processes.String_Vectors.Vector;
   Response : JSON_CLI.Response;
   Command : constant String := (if Recover then "recover" else "start");

   procedure Cleanup is
   begin
      if IO.Is_Open (File) then IO.Close (File); end if;
      if Length (Directory) > 0 then Ada.Directories.Delete_Tree (To_String (Directory)); end if;
      Directory := Null_Unbounded_String;
   end Cleanup;

   procedure Deliver_Request is
   begin
      Directory := To_Unbounded_String (Hostkit.Fs.Create_Temporary_Directory ("qm-assessment-request-"));
      if Length (Directory) = 0 then
         Result := Make_Result (Execution_Error, "cannot create private request directory", "qm.quality.request-file");
         return;
      end if;
      declare
         Path : constant String := To_String (Directory) & "/request.json";
         Text : constant String := Encoded (Expected);
         Bytes : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (Text'Length));
      begin
         for Index in Text'Range loop
            Bytes (Ada.Streams.Stream_Element_Offset (Index - Text'First + 1)) :=
              Ada.Streams.Stream_Element (Character'Pos (Text (Index)));
         end loop;
         IO.Create (File, IO.Out_File, Path);
         IO.Write (File, Bytes);
         IO.Close (File);
         Args.Append (To_Unbounded_String ("--request"));
         Args.Append (To_Unbounded_String (Path));
      end;
   end Deliver_Request;

   procedure Adopt_Response is
   begin
      Decode_Receipt (To_String (Response.Document), Command, Expected, Value, Result);
      if Result.Kind /= Success then return; end if;
      if Response.Exit_Status = 3 then
         if Value.State = Failed_State then
            Result := Make_Result (Execution_Error, "assessment operation failed", "qm.quality.failed");
         else
            Value := (others => <>);
            Result := Make_Result (Incompatible_Contract, "exit and lifecycle disagree", "qm.quality.exit");
         end if;
      elsif Value.State = Failed_State then
         Value := (others => <>);
         Result := Make_Result (Incompatible_Contract, "failed execution has a success exit", "qm.quality.exit");
      end if;
   end Adopt_Response;
begin
   Value := (others => <>);
   if Length (Expected.Document) = 0 or else not Token (Worker) then
      Result := Make_Result (Invalid_Request, "missing assessment request or worker", "qm.quality.binding");
      return;
   end if;
   Result := Make_Result (Success);
   if Recover then
      Args.Append (To_Unbounded_String ("--operation"));
      Args.Append (Expected.Fields (Operation_Field));
   else Deliver_Request;
   end if;
   if Result.Kind /= Success then return; end if;
   Args.Append (To_Unbounded_String ("--worker"));
   Args.Append (To_Unbounded_String (Worker));
   Invoke (Item, Command, Args, Profile, Response);
   Cleanup;
   Result := Response.Status;
   if (Response.Exit_Status = 0 and then Result.Kind = Success) or else
     (Response.Exit_Status = 3 and then Result.Kind = Temporarily_Unavailable
      and then Diagnostic_Strings.Length (Result.Upstream_Code) = 0)
   then Adopt_Response;
   end if;
exception
   when Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error | Ada.IO_Exceptions.Device_Error =>
      Cleanup;
      Result := Make_Result (Execution_Error, "assessment request file delivery failed", "qm.quality.request-file");
end Execute;
