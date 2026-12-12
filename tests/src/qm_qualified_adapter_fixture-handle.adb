separate (QM_Qualified_Adapter_Fixture)
procedure Handle (Done : out Boolean) is
   Context : Quality_Manager.Integration_Contexts.Context;
   Document : Jsonlib.Documents.Document;
   Error : Jsonlib.Errors.Error_Info;
   Result : Operation_Result;
   Reply : Unbounded_String;
   use type Jsonlib.Documents.Value_Kind;

   function Option (Name : String) return String is
   begin
      for Index in 1 .. Ada.Command_Line.Argument_Count - 1 loop
         if Ada.Command_Line.Argument (Index) = "--" & Name then return Ada.Command_Line.Argument (Index + 1); end if;
      end loop;
      return "";
   end Option;
begin
   Done := Ada.Command_Line.Argument_Count >= 2 and then Ada.Command_Line.Argument (1) = "work"
     and then Ada.Command_Line.Argument (2) = "integrate-qualified";
   if not Done then return; end if;
   declare
      Claim : constant String := Read (Option ("integration-request"));
   begin
      Jsonlib.Parsers.Parse
        (Claim, Document, Error, (Max_Depth => 2, Max_Length => 16_384,
                                   Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      pragma Assert (not Jsonlib.Errors.Failed (Error));
      declare
         Node : constant Jsonlib.Documents.Node := Document.Member (Document.Root, "integration_operation");
      begin
         pragma Assert
           (Jsonlib.Documents.Is_Present (Node) and then Document.Kind (Node) = Jsonlib.Documents.String_Value);
         declare
            Prefix : constant String := Path (Document.As_String (Node));
         begin
            Quality_Manager.Integration_Contexts.Decode (Read (Prefix & ".context.json"), Context, Result);
            pragma Assert (Result.Kind = Success);
            pragma Assert (Claim = C.Encode_Claim (Context.Native));
            pragma Assert (Option ("project") = To_String (Context.Native (C.Project_Directory)));
            pragma Assert (Option ("operation-id") = To_String (Context.Native (C.Execution_Operation)));
            if Ada.Directories.Exists (Prefix & ".outcome.json") then
               Ada.Text_IO.Put (Read (Prefix & ".outcome.json"));
               return;
            end if;
            Write (Prefix & ".request.json", C.Encode_Request (Context.Native));
            Quality_Manager.Integration_Authority.Run
              (Read (Prefix & ".database.txt"), Prefix & ".request.json", Reply, Result);
            if Result.Kind /= Success then
               Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Message (Result));
               Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (6));
               return;
            end if;
            Write ("/tmp/qm-adapter-project-integrated", "explicitly simulated qualified native application");
            Write (Prefix & ".outcome.json", QM_Qualified_Integration_Fixture.Outcome
              (Context.Native, Source => "integrated-source"));
            Ada.Text_IO.Put (Read (Prefix & ".outcome.json"));
         end;
      end;
   end;
end Handle;
